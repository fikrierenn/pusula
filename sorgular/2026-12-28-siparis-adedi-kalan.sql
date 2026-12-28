-- Sipariş satırındaki iki adet kolonunun ne taşıdığı (28.12.2026, DerinSISBkm, salt-okunur).
-- Sonuç: ehAdet sipariş edilen adettir. ehAdetN kalan (henüz irsaliyesi gelmemiş) adettir.
-- Tarih: sip.eTarih, 01.09.2026 (dahil) - 29.12.2026 (hariç). Bütün eDurum değerleri dahildir.

-- 1) Toplamlar. Ölçülen, eTip 0: 7.330 satır, ehAdet 773.741, ehAdetN 184.980.
SELECT
    s.eTip,
    COUNT(*) AS satir,
    SUM(a.ehAdet) AS siparis_edilen,
    SUM(a.ehAdetN) AS kalan
FROM dbo.sip AS s WITH (NOLOCK)
    INNER JOIN dbo.sipAyr AS a WITH (NOLOCK) ON s.eID = a.ehID
WHERE
    s.eTip IN (0, 3)
    AND s.eTarih >= '20260901'
    AND s.eTarih < '20261229'
GROUP BY s.eTip;

-- 2) Kalan = sipariş edilen - irsaliyeyle gelen. Ölçülen: 27.511 satırın 27.511'i tutuyor.
WITH gelenler AS (
    SELECT
        i.ehSipID,
        i.ehSipSira,
        SUM(ABS(i.ehAdet)) AS gelen
    FROM dbo.irsAyr AS i WITH (NOLOCK)
    WHERE i.ehSipID > 0
    GROUP BY i.ehSipID, i.ehSipSira
)

SELECT
    COUNT(*) AS satir,
    SUM(CASE WHEN a.ehAdetN = a.ehAdet - ISNULL(g.gelen, 0) THEN 1 ELSE 0 END) AS tutan
FROM dbo.sip AS s WITH (NOLOCK)
    INNER JOIN dbo.sipAyr AS a WITH (NOLOCK) ON s.eID = a.ehID
    LEFT JOIN gelenler AS g ON a.ehID = g.ehSipID AND a.ehSira = g.ehSipSira
WHERE
    s.eTip IN (0, 3)
    AND s.eTarih >= '20260901'
    AND s.eTarih < '20261229';

-- 3) Aynı eşitlik yıllara ve eDurum'a göre (01.01.2023 - 28.12.2026). Ölçülen: 2023, 2025, 2026'da hepsi tutuyor;
--    2024'te 739 satır tutmuyor (23-28.05.2024; 462'si eDurum 1, 277'si eDurum 2).
WITH gelenler AS (
    SELECT
        i.ehSipID,
        i.ehSipSira,
        SUM(ABS(i.ehAdet)) AS gelen
    FROM dbo.irsAyr AS i WITH (NOLOCK)
    WHERE i.ehSipID > 0
    GROUP BY i.ehSipID, i.ehSipSira
)

SELECT
    YEAR(s.eTarih) AS yil,
    s.eDurum,
    COUNT(*) AS satir,
    SUM(CASE WHEN a.ehAdetN = a.ehAdet - ISNULL(g.gelen, 0) THEN 1 ELSE 0 END) AS tutan,
    SUM(CASE WHEN g.gelen IS NULL THEN 1 ELSE 0 END) AS hic_gelmemis
FROM dbo.sip AS s WITH (NOLOCK)
    INNER JOIN dbo.sipAyr AS a WITH (NOLOCK) ON s.eID = a.ehID
    LEFT JOIN gelenler AS g ON a.ehID = g.ehSipID AND a.ehSira = g.ehSipSira
WHERE
    s.eTip IN (0, 3)
    AND s.eTarih >= '20230101'
    AND s.eTarih < '20261229'
GROUP BY YEAR(s.eTarih), s.eDurum;

-- 4) 2026 siparişlerinde eDurum ile malın gelmesi. Ölçülen: eDurum 0 -> 1.037 sipariş (1 tamam, 889 kısmi, 147 hiç);
--    eDurum 1 -> 1.742 sipariş (1.739 tamam, 3 kısmi).
SELECT
    x.eDurum,
    COUNT(*) AS siparis,
    SUM(CASE WHEN x.kalan <= 0 THEN 1 ELSE 0 END) AS tamami_gelen,
    SUM(CASE WHEN x.kalan > 0 AND x.kalan < x.istenen THEN 1 ELSE 0 END) AS bir_kismi_gelen,
    SUM(CASE WHEN x.kalan = x.istenen THEN 1 ELSE 0 END) AS hic_gelmeyen
FROM (
    SELECT
        s.eID,
        s.eDurum,
        SUM(a.ehAdet) AS istenen,
        SUM(a.ehAdetN) AS kalan
    FROM dbo.sip AS s WITH (NOLOCK)
        INNER JOIN dbo.sipAyr AS a WITH (NOLOCK) ON s.eID = a.ehID
    WHERE
        s.eTip IN (0, 3)
        AND s.eTarih >= '20260101'
        AND s.eTarih < '20261229'
    GROUP BY s.eID, s.eDurum
) AS x
GROUP BY x.eDurum;
