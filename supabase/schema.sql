-- NeuroScore — Supabase (PostgreSQL) şeması
-- Supabase Dashboard > SQL Editor içinde bütün dosyayı bir kerede çalıştır.
-- Yeniden çalıştırılabilir (idempotent) olacak şekilde yazıldı.
--
-- Tasarım:
--   * game_results yalnızca submit_result() RPC'si ile eklenir; istemci tabloya
--     doğrudan yazamaz. Skor sunucuda ham metriklerden yeniden hesaplanır.
--   * Skor formülleri saf (auth'a bağlı olmayan) score_* fonksiyonlarıdır ve
--     TAMSAYI aritmetiği kullanır; lib/games/core/score_utils.dart ile birebir
--     aynı sonucu verir. Bir formülü değiştirirsen ikisini birlikte değiştir ve
--     supabase/test_scores.sql + test/score_utils_test.dart dosyalarını güncelle.
--   * Liderlik tablosu bir view'dır; ayrı bir belgeyi elle senkronize etmeyiz.

-- ---------------------------------------------------------------- tablolar
create table if not exists public.games (
  id     text primary key,
  title  text not null,
  domain text not null
);

insert into public.games (id, title, domain) values
  ('reaction_time', 'Refleks',      'speed_attention'),
  ('stroop',        'Odak',         'attention_inhibition'),
  ('memory',        'Hafıza',       'memory'),
  ('odd_one_out',   'Farklıyı Bul', 'attention')
on conflict (id) do nothing;

create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  created_at   timestamptz not null default now()
);

create table if not exists public.game_results (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  game_id     text not null references public.games (id),
  difficulty  text not null default 'easy'
              check (difficulty in ('easy', 'medium', 'hard')),
  game_score  int  not null check (game_score between 0 and 100),
  duration_ms int  not null default 0 check (duration_ms >= 0),
  metrics     jsonb not null default '{}',
  created_at  timestamptz not null default now()
);

create index if not exists game_results_user_time_idx
  on public.game_results (user_id, created_at desc);
create index if not exists game_results_rank_idx
  on public.game_results (game_id, difficulty, game_score desc);

-- ------------------------------------------------- profil otomatik oluşturma
-- Kayıt sırasında signUp(data: {'display_name': ...}) ile gelen ad kullanılır.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_name text;
begin
  v_name := left(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), 40);
  if v_name = '' then
    v_name := 'Anonim';
  end if;
  insert into public.profiles (id, display_name) values (new.id, v_name)
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ------------------------------------------------------- skor formülleri (saf)
-- Hepsi tamsayı girer/çıkar; yarım değerler yukarı yuvarlanır (Dart'taki
-- ScoreUtils.roundDiv ile aynı kural). Yalnızca negatif olmayan değerler için.
create or replace function public.round_div(n int, d int)
returns int language sql immutable as
$$ select (2 * n + d) / (2 * d) $$;

-- v'yi [lo, hi] aralığına sıkıştırıp 0–100'e çevirir.
create or replace function public.map_range_100(v int, lo int, hi int)
returns int language sql immutable as
$$ select case when hi <= lo then 0
               else public.round_div((greatest(lo, least(hi, v)) - lo) * 100, hi - lo)
          end $$;

-- Refleks: denemelerin ORTANCASI 200–500 ms arasında 100→0; erken dokunuş -8.
create or replace function public.score_reaction(typical_ms int, false_starts int)
returns int language sql immutable as
$$ select greatest(0, least(100,
     100 - public.map_range_100(typical_ms, 200, 500) - false_starts * 8)) $$;

-- Odak (Stroop): doğruluk %70 + hız %30 (doğru cevapların ortalama süresi,
-- 600–2500 ms arası).
create or replace function public.score_stroop(total int, correct int, avg_correct_rt_ms int)
returns int language sql immutable as
$$ select case when total <= 0 then 0 else greatest(0, least(100,
     public.round_div(correct * 70, total)
     + public.round_div(
         (case when correct = 0 then 0
               else 100 - public.map_range_100(avg_correct_rt_ms, 600, 2500) end) * 3,
         10))) end $$;

-- Hafıza: doğruluk %80 (fazla deneme başına -10) + süre %20 (hedef süre =
-- eş sayısı x 2.5 sn; hedefin 4 katında hız puanı 0).
create or replace function public.score_memory(attempts int, pairs int, duration_ms int)
returns int language sql immutable as
$$ select greatest(0, least(100,
     public.round_div(greatest(0, least(100, 100 - (attempts - pairs) * 10)) * 80, 100)
     + public.round_div(
         (100 - public.map_range_100(duration_ms, pairs * 2500, pairs * 10000)) * 20,
         100))) $$;

-- Farklıyı bul: doğruluk %60 + hız %20 (400–3000 ms) + ulaşılan seviye (0–2) x 10.
create or replace function public.score_odd_one_out(
  total int, correct int, avg_rt_ms int, peak_level int)
returns int language sql immutable as
$$ select case when total <= 0 then 0 else greatest(0, least(100,
     public.round_div(correct * 60, total)
     + public.round_div((100 - public.map_range_100(avg_rt_ms, 400, 3000)) * 20, 100)
     + greatest(0, least(2, peak_level)) * 10)) end $$;

-- ------------------------------------------- sonuç gönderme (RPC) + doğrulama
-- Skor istemciden ALINMAZ; metriklerden burada hesaplanır.
create or replace function public.submit_result(
  p_game_id     text,
  p_difficulty  text,
  p_duration_ms int,
  p_metrics     jsonb
)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid     uuid := auth.uid();
  v_score   int;
  v_n       int;
  v_avg     numeric;
  v_med     float8;
  v_sum     numeric;
  v_min_t   numeric;
  v_max_t   numeric;
  v_false   numeric;
  v_correct numeric;
  v_total   numeric;
  v_attempt numeric;
  v_pairs   numeric;
  v_peak    numeric;
  v_times   jsonb;
begin
  if v_uid is null then
    raise exception 'Giriş yapılmamış' using errcode = '28000';
  end if;
  if p_difficulty not in ('easy', 'medium', 'hard') then
    raise exception 'Geçersiz zorluk: %', p_difficulty using errcode = '22023';
  end if;
  if p_duration_ms is null or p_duration_ms < 0 or p_duration_ms > 3600000 then
    raise exception 'Geçersiz süre' using errcode = '22023';
  end if;
  if p_metrics is null or jsonb_typeof(p_metrics) <> 'object'
     or length(p_metrics::text) > 4000 then
    raise exception 'Geçersiz metrikler' using errcode = '22023';
  end if;

  -- Sıklık sınırı: bir kullanıcı veritabanını sonuç satırlarıyla şişiremesin.
  -- Aynı kullanıcının eş zamanlı çağrıları sırayla işlensin diye kilit alınır.
  perform pg_advisory_xact_lock(hashtext(v_uid::text));
  if (select count(*) from public.game_results
      where user_id = v_uid and created_at > now() - interval '1 minute') >= 10
     or (select count(*) from public.game_results
      where user_id = v_uid and created_at > now() - interval '1 day') >= 500 then
    raise exception 'Çok sık sonuç gönderiliyor' using errcode = '54000';
  end if;

  if p_game_id = 'reaction_time' then
    v_times := p_metrics -> 'reactionTimesMs';
    if v_times is null or jsonb_typeof(v_times) <> 'array' then
      raise exception 'reactionTimesMs eksik' using errcode = '22023';
    end if;
    select count(*),
           percentile_cont(0.5) within group (order by e::float8),
           min(e::numeric), max(e::numeric), sum(e::numeric)
      into v_n, v_med, v_min_t, v_max_t, v_sum
      from jsonb_array_elements_text(v_times) as e;
    v_false := (p_metrics ->> 'falseStartCount')::numeric;
    -- Makullük: her tur yeşilden önce en az 2 sn bekletir ve tepki süreleri
    -- toplamı oyun süresine sığmalıdır.
    if v_n < 1 or v_n > 20 or v_false is null or v_false < 0 or v_false > 100
       or v_min_t < 100 or v_max_t > 60000
       or p_duration_ms < v_n * 2000 or p_duration_ms < v_sum then
      raise exception 'Geçersiz refleks metrikleri' using errcode = '22023';
    end if;
    v_score := public.score_reaction(floor(v_med)::int, v_false::int);

  elsif p_game_id = 'stroop' then
    v_total   := (p_metrics ->> 'totalRounds')::numeric;
    v_correct := (p_metrics ->> 'correctCount')::numeric;
    v_times   := p_metrics -> 'correctResponseTimesMs';
    if v_total is null or v_correct is null or v_times is null
       or jsonb_typeof(v_times) <> 'array'
       or v_total < 1 or v_total > 100 or v_correct < 0 or v_correct > v_total then
      raise exception 'Geçersiz stroop metrikleri' using errcode = '22023';
    end if;
    select count(*), coalesce(floor(avg(e::numeric)), 0),
           coalesce(min(e::numeric), 100), coalesce(max(e::numeric), 100),
           coalesce(sum(e::numeric), 0)
      into v_n, v_avg, v_min_t, v_max_t, v_sum
      from jsonb_array_elements_text(v_times) as e;
    -- Makullük: her soru en az ~300 ms sürer (tepki + geri bildirim).
    if v_n <> v_correct or v_min_t < 100 or v_max_t > 60000
       or p_duration_ms < v_total * 300 or p_duration_ms < v_sum then
      raise exception 'Geçersiz tepki süreleri' using errcode = '22023';
    end if;
    v_score := public.score_stroop(v_total::int, v_correct::int, v_avg::int);

  elsif p_game_id = 'memory' then
    v_attempt := (p_metrics ->> 'attempts')::numeric;
    v_pairs   := (p_metrics ->> 'totalPairs')::numeric;
    -- Her deneme arayüzde en az ~520 ms sürer; süre bunun çok altındaysa sahte.
    if v_attempt is null or v_pairs is null
       or v_pairs < 2 or v_pairs > 30 or v_attempt < v_pairs or v_attempt > 1000
       or p_duration_ms < v_attempt * 400 then
      raise exception 'Geçersiz hafıza metrikleri' using errcode = '22023';
    end if;
    v_score := public.score_memory(v_attempt::int, v_pairs::int, p_duration_ms);

  elsif p_game_id = 'odd_one_out' then
    v_total   := (p_metrics ->> 'roundCount')::numeric;
    v_correct := (p_metrics ->> 'correctCount')::numeric;
    v_peak    := (p_metrics ->> 'peakLevel')::numeric;
    v_times   := p_metrics -> 'responseTimesMs';
    if v_total is null or v_correct is null or v_times is null or v_peak is null
       or jsonb_typeof(v_times) <> 'array' or v_peak < 0 or v_peak > 2
       or v_total < 1 or v_total > 100 or v_correct < 0 or v_correct > v_total then
      raise exception 'Geçersiz farklıyı-bul metrikleri' using errcode = '22023';
    end if;
    select count(*), coalesce(floor(avg(e::numeric)), 0),
           coalesce(min(e::numeric), 100), coalesce(max(e::numeric), 100),
           coalesce(sum(e::numeric), 0)
      into v_n, v_avg, v_min_t, v_max_t, v_sum
      from jsonb_array_elements_text(v_times) as e;
    -- Makullük: her tur en az ~250 ms sürer; süreler toplamı oyun süresine sığar.
    if v_n <> v_total or v_min_t < 100 or v_max_t > 60000
       or p_duration_ms < v_total * 250 or p_duration_ms < v_sum then
      raise exception 'Geçersiz tepki süreleri' using errcode = '22023';
    end if;
    v_score := public.score_odd_one_out(
      v_total::int, v_correct::int, v_avg::int, v_peak::int);

  else
    raise exception 'Bilinmeyen oyun: %', p_game_id using errcode = '22023';
  end if;

  insert into public.game_results
    (user_id, game_id, difficulty, game_score, duration_ms, metrics)
  values
    (v_uid, p_game_id, p_difficulty, v_score, p_duration_ms, p_metrics);

  return v_score;
end;
$$;

-- ----------------------------------------------------------------- görünümler
-- Liderlik: her OYUN için en iyi skor (zorluklar arasında en yükseği), oyunlar
-- toplanır. Ana ekrandaki "toplam" ile aynı tanım. Görünüm sahibinin yetkisiyle
-- çalışır (başkalarının ham sonuçlarına erişim vermeden toplam gösterebilmek için).
-- Başkalarının kullanıcı kimliği (user_id) DIŞARI VERİLMEZ; yalnızca ad, toplam
-- ve "bu satır ben miyim" bilgisi döner.
-- (Sütun kümesi değiştiği için görünüm önce silinir; veri tutmaz, güvenlidir.)
drop view if exists public.leaderboard;
create view public.leaderboard as
select p.display_name as display_name,
       sum(b.best)::int as total_score,
       count(*)::int    as boards_played,
       (p.id = auth.uid()) as is_me
from (
  select user_id, game_id, max(game_score) as best
  from public.game_results
  group by user_id, game_id
) b
join public.profiles p on p.id = b.user_id
group by p.id, p.display_name
order by total_score desc
limit 100;

-- Kişisel rekorlar: RLS çağıranın yetkisiyle uygulanır.
create or replace view public.my_bests
with (security_invoker = true) as
select game_id,
       max(game_score)::int as best_score,
       count(*)::int as plays,
       round(avg(game_score))::int as avg_score
from public.game_results
group by game_id;

-- ------------------------------------------------------------------ güvenlik
alter table public.games        enable row level security;
alter table public.profiles     enable row level security;
alter table public.game_results enable row level security;

drop policy if exists "oyunlar okunur"        on public.games;
drop policy if exists "profiller okunur"      on public.profiles;
drop policy if exists "kendi profilini güncelle" on public.profiles;
drop policy if exists "kendi sonuçlarını oku" on public.game_results;

create policy "oyunlar okunur" on public.games
  for select to authenticated using (true);
-- Başkalarının adı yalnızca liderlik görünümü üzerinden görünür.
create policy "profiller okunur" on public.profiles
  for select to authenticated using (id = auth.uid());
create policy "kendi profilini güncelle" on public.profiles
  for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
create policy "kendi sonuçlarını oku" on public.game_results
  for select to authenticated using (user_id = auth.uid());
-- game_results için insert/update/delete politikası YOK: yazma yalnızca
-- submit_result() üzerinden olur.

-- Yetkiler: anonim kullanıcı hiçbir şeye erişemez.
revoke all on public.games, public.profiles, public.game_results from anon, authenticated;
revoke all on public.leaderboard, public.my_bests from anon, authenticated;
grant select on public.games to authenticated;
grant select on public.profiles to authenticated;
grant update (display_name) on public.profiles to authenticated;
grant select on public.game_results to authenticated;
grant select on public.leaderboard, public.my_bests to authenticated;

revoke all on function public.submit_result(text, text, int, jsonb) from public, anon;
grant execute on function public.submit_result(text, text, int, jsonb) to authenticated;

-- Skor yardımcıları yalnızca submit_result (security definer) içinden kullanılır;
-- API üzerinden çağrılmalarına gerek yok.
revoke all on function
  public.round_div(int, int),
  public.map_range_100(int, int, int),
  public.score_reaction(int, int),
  public.score_stroop(int, int, int),
  public.score_memory(int, int, int),
  public.score_odd_one_out(int, int, int, int)
from public, anon, authenticated;
