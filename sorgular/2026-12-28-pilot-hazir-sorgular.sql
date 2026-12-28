-- Merkezi veri erişimi pilotu: satın alma ve iç denetime açılan hazır sorgular (28.12.2026).
-- Yalnız pilotta izinli tablo ve kolonlar kullanılır. Mağaza: 1 FSM, 4477 Özlüce, 4478 İst. Yolu.
-- 583160 atık kâğıt alımıdır, kasada iade gibi yazılır; 68539 yemek malzemesi ile 79405 kargo gideri mağaza malı değildir. Üçü
--     de dışarıda tutulur.
-- Kasa özeti faturalı satışların çoğunu içermez (mağazaya göre tutarın yaklaşık yüzde 1-4'ü).

-- pilot-magaza-satis-son30: Mağaza bazında son 30 günün net kasa satışı, adet ve tutar (KDV dahil, iade düşülmüş, faturalı
--     satışların çoğu ve bugün hariç)
SELECT
    s.posMekan AS magaza,
    SUM(s.satAdet - s.iadeAdet) AS net_adet,
    SUM(s.satTutar - s.iadeTutar) AS net_tutar_kdvdahil
FROM dbo.posOzetUrun AS s WITH (NOLOCK)
WHERE
    s.posMekan IN (1, 4477, 4478)
    AND s.posStkID <> 583160
    AND s.posTarih >= DATEADD(DAY, -30, CONVERT(DATE, GETDATE())) AND s.posTarih < CONVERT(DATE, GETDATE())
GROUP BY s.posMekan;

-- pilot-magaza-satis-aylik: Mağaza bazında bu yılın aylık net kasa satışı (KDV dahil, iade düşülmüş, faturalı satışların çoğu ve
--     bugün hariç)
SELECT
    YEAR(s.posTarih) AS yil,
    MONTH(s.posTarih) AS ay,
    s.posMekan AS magaza,
    SUM(s.satAdet - s.iadeAdet) AS net_adet,
    SUM(s.satTutar - s.iadeTutar) AS net_tutar_kdvdahil
FROM dbo.posOzetUrun AS s WITH (NOLOCK)
WHERE
    s.posMekan IN (1, 4477, 4478)
    AND s.posStkID <> 583160
    AND s.posTarih >= DATEFROMPARTS(YEAR(GETDATE()), 1, 1)
    AND s.posTarih < CONVERT(DATE, GETDATE())
GROUP BY YEAR(s.posTarih), MONTH(s.posTarih), s.posMekan;

-- pilot-kategori-satis-son30: Ana kategori ve mağaza bazında son 30 günün net kasa satışı (KDV dahil, iade düşülmüş, faturalı
--     satışların çoğu ve bugün hariç)
SELECT
    u.KatAna AS ana_kategori,
    s.posMekan AS magaza,
    SUM(s.satAdet - s.iadeAdet) AS net_adet,
    SUM(s.satTutar - s.iadeTutar) AS net_tutar_kdvdahil
FROM dbo.posOzetUrun AS s WITH (NOLOCK)
    LEFT JOIN bkm.UrunBilgi AS u WITH (NOLOCK) ON s.posStkID = u.stkID
WHERE
    s.posMekan IN (1, 4477, 4478)
    AND s.posStkID <> 583160
    AND s.posTarih >= DATEADD(DAY, -30, CONVERT(DATE, GETDATE())) AND s.posTarih < CONVERT(DATE, GETDATE())
GROUP BY u.KatAna, s.posMekan;

-- pilot-magaza-stok-kategori: Mağaza ve ana kategori bazında eldeki stok adedi ile eksi stoklu ürün sayısı
SELECT
    u.KatAna AS ana_kategori,
    t.ehMekan AS magaza,
    SUM(CASE WHEN t.stok > 0 THEN t.stok ELSE 0 END) AS eldeki_adet,
    SUM(CASE WHEN t.stok > 0 THEN 1 ELSE 0 END) AS stoklu_urun,
    SUM(CASE WHEN t.stok < 0 THEN 1 ELSE 0 END) AS eksi_stoklu_urun
FROM dbo.stokSon_vw AS t WITH (NOLOCK)
    LEFT JOIN bkm.UrunBilgi AS u WITH (NOLOCK) ON t.ehstkID = u.stkID
WHERE t.ehMekan IN (1, 4477, 4478) AND t.ehstkID NOT IN (68539, 79405)
GROUP BY u.KatAna, t.ehMekan;

-- pilot-stok-var-satis-yok-90: Mağazada en az 20 adet stoğu olup son 90 günde kasada hiç satılmamış ürünler, stoğu en çok olan
--     200 satır (yeni gelen de düşebilir)
SELECT TOP (200)
    t.ehMekan AS magaza,
    t.ehstkID AS stkID,
    u.stkAd AS urun,
    u.KatAna AS ana_kategori,
    t.stok
FROM dbo.stokSon_vw AS t WITH (NOLOCK)
    LEFT JOIN bkm.UrunBilgi AS u WITH (NOLOCK) ON t.ehstkID = u.stkID
WHERE
    t.ehMekan IN (1, 4477, 4478)
    AND t.ehstkID NOT IN (68539, 79405)
    AND t.stok >= 20
    AND NOT EXISTS (
        SELECT 1 FROM dbo.posOzetUrun AS s WITH (NOLOCK)
        WHERE
            s.posStkID = t.ehstkID AND s.posMekan = t.ehMekan AND s.satAdet > 0
            AND s.posTarih >= DATEADD(DAY, -90, CONVERT(DATE, GETDATE()))
    )
ORDER BY t.stok DESC, t.ehMekan ASC, t.ehstkID ASC;

-- pilot-hizli-satan-az-stok: Son 30 günde en az 30 adet satılan ve mağaza stoğu 7 günden az yetecek ürünler, en acil 200 satır
--     (eksi stok eksi gün görünür)
SELECT TOP (200)
    x.posMekan AS magaza,
    x.posStkID AS stkID,
    u.stkAd AS urun,
    x.net_adet AS satis_30gun,
    ISNULL(t.stok, 0) AS stok,
    CONVERT(DECIMAL(10, 1), ISNULL(t.stok, 0) * 30.0 / NULLIF(x.net_adet, 0)) AS yeterlilik_gun
FROM (
    SELECT
        s.posMekan,
        s.posStkID,
        SUM(s.satAdet - s.iadeAdet) AS net_adet
    FROM dbo.posOzetUrun AS s WITH (NOLOCK)
    WHERE
        s.posMekan IN (1, 4477, 4478)
        AND s.posTarih >= DATEADD(DAY, -30, CONVERT(DATE, GETDATE())) AND s.posTarih < CONVERT(DATE, GETDATE())
    GROUP BY s.posMekan, s.posStkID
) AS x
    INNER JOIN bkm.UrunBilgi AS u WITH (NOLOCK) ON x.posStkID = u.stkID
    LEFT JOIN dbo.stokSon_vw AS t WITH (NOLOCK) ON x.posStkID = t.ehstkID AND x.posMekan = t.ehMekan
WHERE
    x.net_adet >= 30
    AND (t.stok IS NULL OR t.stok * 30.0 < x.net_adet * 7)
ORDER BY yeterlilik_gun ASC, x.net_adet DESC, x.posMekan ASC, x.posStkID ASC;

-- pilot-iadesi-yuksek-urun: Son 90 günde kasada en az 20 adet satılıp yüzde 20'sinden fazlası iade dönen ürünler, iade oranı en
--     yüksek 200 satır (bugün hariç)
SELECT TOP (200)
    s.posStkID AS stkID,
    u.stkAd AS urun,
    SUM(s.satAdet) AS satis_adet,
    SUM(s.iadeAdet) AS iade_adet,
    CONVERT(DECIMAL(10, 1), SUM(s.iadeAdet) * 100.0 / SUM(s.satAdet)) AS iade_yuzde
FROM dbo.posOzetUrun AS s WITH (NOLOCK)
    INNER JOIN bkm.UrunBilgi AS u WITH (NOLOCK) ON s.posStkID = u.stkID
WHERE
    s.posMekan IN (1, 4477, 4478)
    AND s.posStkID <> 583160
    AND s.posTarih >= DATEADD(DAY, -90, CONVERT(DATE, GETDATE()))
    AND s.posTarih < CONVERT(DATE, GETDATE())
GROUP BY s.posStkID, u.stkAd
HAVING SUM(s.satAdet) >= 20 AND SUM(s.iadeAdet) > SUM(s.satAdet) * 0.2
ORDER BY iade_yuzde DESC, s.posStkID ASC;

-- pilot-transfer-son30: Son 30 günde mağazalara giren ve çıkan transfer adedi, bugün hariç (13 depodan mağazaya, 9 mağazadan
--     depoya, 8 mağazalar arası)
SELECT
    h.ehMekan AS magaza,
    h.ehTip AS hareket_tipi,
    SUM(CASE WHEN h.ehAdetN > 0 THEN h.ehAdetN ELSE 0 END) AS giren_adet,
    SUM(CASE WHEN h.ehAdetN < 0 THEN -h.ehAdetN ELSE 0 END) AS cikan_adet
FROM dbo.irsHrk AS h WITH (NOLOCK)
WHERE
    h.ehMekan IN (1, 4477, 4478) AND h.ehTip IN (8, 9, 13)
    AND h.ehTrhS >= DATEADD(DAY, -30, CONVERT(DATE, GETDATE()))
    AND h.ehTrhS < CONVERT(DATE, GETDATE())
GROUP BY h.ehMekan, h.ehTip;

-- pilot-alis-siparisi-aylik: Son 6 takvim ayında tedarikçilere verilen siparişlerin aylık sayısı (0 alış, 3 yerel alım; içinde
--     olunan ay yarım, ürün adedi değil)
SELECT
    YEAR(s.eTarihS) AS yil,
    MONTH(s.eTarihS) AS ay,
    s.eTip AS siparis_tipi,
    COUNT(*) AS siparis_sayisi,
    COUNT(DISTINCT s.eFirma) AS tedarikci_sayisi
FROM dbo.sip AS s WITH (NOLOCK)
WHERE
    s.eTip IN (0, 3)
    AND s.eTarihS >= DATEADD(MONTH, -5, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))
GROUP BY YEAR(s.eTarihS), MONTH(s.eTarihS), s.eTip;

-- pilot-alis-siparisi-adet-aylik: Son 6 takvim ayında tedarikçilere verilen siparişlerin aylık sayısı ve istenen ürün adedi
--     (0 alış, 3 yerel alım; içinde olunan ay yarım; istenen adettir, gelen değil)
SELECT
    YEAR(s.eTarihS) AS yil,
    MONTH(s.eTarihS) AS ay,
    s.eTip AS siparis_tipi,
    COUNT(DISTINCT s.eID) AS siparis_sayisi,
    COUNT(DISTINCT s.eFirma) AS tedarikci_sayisi,
    SUM(a.ehAdet) AS istenen_adet
FROM dbo.sip AS s WITH (NOLOCK)
    LEFT JOIN dbo.sipAyr AS a WITH (NOLOCK) ON s.eID = a.ehID
WHERE
    s.eTip IN (0, 3)
    AND s.eTarihS >= DATEADD(MONTH, -5, DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))
GROUP BY YEAR(s.eTarihS), MONTH(s.eTarihS), s.eTip;

-- pilot-sayimlar-durum-aylik: Bu yıl mağaza ve ay bazında stok sayımları: toplam, iptal edilen, kesinleşen (bugün hariç)
SELECT
    MONTH(b.SayimTarihi) AS ay,
    b.MekanId AS magaza,
    COUNT(*) AS emir_sayisi,
    SUM(CASE WHEN b.Iptal = 1 THEN 1 ELSE 0 END) AS iptal,
    SUM(CASE WHEN b.Kesinlesti = 1 AND b.Iptal = 0 THEN 1 ELSE 0 END) AS kesinlesen
FROM bkm.SayimEmirBaslik AS b WITH (NOLOCK)
WHERE
    b.MekanId IN (1, 4477, 4478)
    AND b.SayimTarihi >= DATEFROMPARTS(YEAR(GETDATE()), 1, 1)
    AND b.SayimTarihi < CONVERT(DATE, GETDATE())
GROUP BY MONTH(b.SayimTarihi), b.MekanId;
