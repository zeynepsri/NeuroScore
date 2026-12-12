-- Skor formülü testleri. schema.sql çalıştırıldıktan sonra SQL Editor'de
-- çalıştırılabilir; giriş gerektirmez, veri yazmaz. Bir hata olursa EXCEPTION atar.
--
-- Beklenen değerler, formülün sözlü tanımından (kesirli sayılarla, "yarıyı
-- yukarı yuvarla") bağımsız hesaplandı ve test/score_utils_test.dart içindeki
-- değerlerle birebir aynıdır.
do $$
declare
  failures text := '';
begin
  create temp table if not exists _t (name text, got int, want int) on commit drop;
  delete from _t;

  insert into _t values
    -- Refleks: score_reaction(ortanca ms, erken dokunuş)
    ('reaction 200/0',  public.score_reaction(200, 0), 100),
    ('reaction 250/0',  public.score_reaction(250, 0), 83),
    ('reaction 300/1',  public.score_reaction(300, 1), 59),
    ('reaction 350/2',  public.score_reaction(350, 2), 34),
    ('reaction 500/0',  public.score_reaction(500, 0), 0),
    ('reaction 800/3',  public.score_reaction(800, 3), 0),
    ('reaction 375/0',  public.score_reaction(375, 0), 42),
    ('reaction 225/0',  public.score_reaction(225, 0), 92),
    -- Odak: score_stroop(toplam, doğru, doğruların ort. ms)
    ('stroop 20/20/600',  public.score_stroop(20, 20, 600), 100),
    ('stroop 20/20/1000', public.score_stroop(20, 20, 1000), 94),
    ('stroop 20/15/1500', public.score_stroop(20, 15, 1500), 69),
    ('stroop 20/0/0',     public.score_stroop(20, 0, 0), 0),
    ('stroop 20/10/2500', public.score_stroop(20, 10, 2500), 35),
    ('stroop 20/19/700',  public.score_stroop(20, 19, 700), 96),
    ('stroop 20/13/1234', public.score_stroop(20, 13, 1234), 66),
    -- Hafıza: score_memory(deneme, eş sayısı, süre ms)
    ('memory 4/4/10000',   public.score_memory(4, 4, 10000), 100),
    ('memory 4/4/20000',   public.score_memory(4, 4, 20000), 93),
    ('memory 6/4/40000',   public.score_memory(6, 4, 40000), 64),
    ('memory 12/8/25000',  public.score_memory(12, 8, 25000), 66),
    ('memory 30/12/60000', public.score_memory(30, 12, 60000), 13),
    ('memory 12/12/30000', public.score_memory(12, 12, 30000), 100),
    ('memory 15/12/90000', public.score_memory(15, 12, 90000), 63),
    -- Farklıyı bul: score_odd_one_out(tur, doğru, ort. ms, en yüksek seviye)
    ('odd 15/15/400/2',  public.score_odd_one_out(15, 15, 400, 2), 100),
    ('odd 15/15/1000/1', public.score_odd_one_out(15, 15, 1000, 1), 85),
    ('odd 15/10/1800/0', public.score_odd_one_out(15, 10, 1800, 0), 49),
    ('odd 15/0/3000/0',  public.score_odd_one_out(15, 0, 3000, 0), 0),
    ('odd 15/12/2000/2', public.score_odd_one_out(15, 12, 2000, 2), 76),
    ('odd 15/14/777/1',  public.score_odd_one_out(15, 14, 777, 1), 83);

  select coalesce(string_agg(name || ': bulunan ' || got || ', beklenen ' || want, E'\n'), '')
    into failures from _t where got is distinct from want;

  if failures <> '' then
    raise exception E'Skor testleri başarısız:\n%', failures;
  end if;
  raise notice 'Tüm skor testleri geçti (% vaka).', (select count(*) from _t);
end;
$$;
