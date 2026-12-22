const mathSeed = r'''
#3
s|47 + 38 = ?|85|75|86|95
s|92 − 47 = ?|45|55|35|49
s|6 · 7 = ?|42|36|48|49
s|56 : 8 = ?|7|6|8|9
w|9 · 9 = ?|81
t|1 metrde 100 santimetr bar.|+
s|Kwadratyň näçe tarapy bar?|4|3|5|6
w|1 sagatda näçe minut bar?|60
s|Iň uly san haýsy?|908|890|809|899
t|17 jübüt san.|-
#4
s|325 · 4 = ?|1300|1200|1325|900
s|624 : 6 = ?|104|14|140|114
s|Gönüburçlugyň taraplary 8 sm we 5 sm. Meýdany näçe?|40 sm²|13 sm²|26 sm²|45 sm²
s|Gönüburçlugyň taraplary 8 sm we 5 sm. Perimetri näçe?|26 sm|40 sm|13 sm|21 sm
w|1 kilogramda näçe gram bar?|1000
s|Haýsy drob iň uly?|1/2|1/3|1/4|1/8
t|1 tonna 1000 kilograma deňdir.|+
s|500 − 125 · 2 = ?|250|750|375|350
w|7 · 8 + 4 = ?|60
t|Islendik sany 0-a köpeltsek, 1 bolýar.|-
#5
s|3/4 + 1/4 = ?|1|1/2|3/8|2
s|2,5 + 3,75 = ?|6,25|5,80|6,00|5,25
s|0,6 · 0,5 = ?|0,3|3|0,03|1,1
s|200 sanynyň 15 %-i näçe?|30|15|35|20
w|x + 27 = 63 bolsa, x = ?|36
t|Göni burç 90°-a deňdir.|+
s|12 we 18 sanlarynyň iň uly umumy bölüjisi haýsy?|6|3|9|36
s|4 we 6 sanlarynyň iň kiçi umumy kratnysy haýsy?|12|24|2|10
w|5³ = ?|125
t|1 bir ýönekeý sandyr.|-
#6
s|−8 + 3 = ?|−5|5|−11|11
s|(−4) · (−6) = ?|24|−24|10|−10
s|2/3 · 3/5 = ?|2/5|5/8|6/8|1/5
s|3/4 : 3/8 = ?|2|9/32|1/2|4
w|−17 sanynyň moduly näçä deň?|17
s|3 : 5 = x : 20 deňlemede x näçe?|12|15|10|8
t|Tegelegiň meýdany πr² formula bilen tapylýar.|+
s|40 sanynyň 25 %-i näçe?|10|8|15|20
w|5x = 45 bolsa, x = ?|9
t|Otrisatel san noldan uludyr.|-
#7
s|2x + 5 = 17 bolsa, x = ?|6|11|7|5
s|a² · a³ = ?|a⁵|a⁶|a|2a⁵
s|(a + b)² = ?|a² + 2ab + b²|a² + b²|a² + ab + b²|2a + 2b
s|Üçburçlugyň burçlarynyň jemi näçe?|180°|90°|360°|270°
w|Üçburçlugyň iki burçy 50° we 60°. Üçünji burçy näçe gradus?|70
s|(x − 3)(x + 3) = ?|x² − 9|x² + 9|x² − 6x + 9|x² − 6
t|Deňýanly üçburçlugyň esasyndaky burçlary deňdir.|+
s|y = 3x − 2 funksiýada x = 4 bolsa, y näçe?|10|12|14|5
w|2⁵ = ?|32
t|Wertikal burçlaryň jemi hemişe 90°-dyr.|-
#8
s|√144 = ?|12|14|72|11
s|x² − 5x + 6 = 0 deňlemäniň kökleri haýsylar?|2 we 3|−2 we −3|1 we 6|−1 we 6
s|Gönüburçly üçburçlugyň katetleri 3 we 4. Gipotenuzasy näçe?|5|7|6|25
s|Parallelogramyň meýdany nähili tapylýar?|esasy × beýikligi|taraplarynyň jemi|esasy × beýikligi : 2|diagonallarynyň jemi
w|x² = 81 deňlemäniň položitel kökü näçe?|9
t|Kwadrat deňlemäniň diskriminanty D = b² − 4ac.|+
s|√50 = ?|5√2|2√5|25√2|10√5
s|Rombyň diagonallary 6 we 8. Meýdany näçe?|24|48|14|20
w|(−3)² + 4² = ?|25
t|√2 rasional sandyr.|-
#9
s|Arifmetik progressiýada a₁ = 3, d = 4. a₅ näçe?|19|23|15|20
s|Geometrik progressiýada b₁ = 2, q = 3. b₄ näçe?|54|18|162|24
s|x² − 4 < 0 deňsizligiň çözüwi haýsy?|−2 < x < 2|x < −2|x > 2|x ≠ 2
s|sin 30° = ?|1/2|√3/2|1|√2/2
s|cos 60° = ?|1/2|√3/2|0|1
w|y = x² − 6x + 5 parabolanyň depesiniň absissasy näçe?|3
t|sin²α + cos²α = 1.|+
s|Töweregiň uzynlygy haýsy formula bilen tapylýar?|2πr|πr²|πr|4πr²
w|1 + 2 + 3 + … + 10 = ?|55
t|Töwerege içinden çyzylan göni burç diametre däl-de, radiusa daýanýar.|-
#10
s|log₂ 8 = ?|3|4|2|16
s|lg 1000 = ?|3|100|10|4
s|sin 90° = ?|1|0|−1|1/2
s|tg 45° = ?|1|0|√3|√2/2
s|2ˣ = 32 bolsa, x = ?|5|16|4|6
w|8 sanynyň kub köki näçe?|2
t|Bir tekizlige perpendikulýar iki göni çyzyk biri-birine paralleldir.|+
s|Kubuň gapyrgasy 3 sm. Göwrümi näçe?|27 sm³|9 sm³|18 sm³|54 sm³
w|log₅ 25 = ?|2
t|cos 0° = 0.|-
#11
s|(x³)′ = ?|3x²|x²|3x|x⁴/4
s|(sin x)′ = ?|cos x|−cos x|sin x|−sin x
s|(5x + 2)′ = ?|5|2|5x|7
s|∫2x dx = ?|x² + C|2 + C|2x² + C|x + C
s|Silindriň göwrümi haýsy formula bilen tapylýar?|πr²h|2πrh|πrh/3|4πr³/3
w|f(x) = x² bolsa, f′(4) = ?|8
t|Şaryň göwrümi (4/3)πr³-e deňdir.|+
s|5 elementden 2-den näçe utgaşdyrma düzüp bolar?|10|20|25|7
w|4! = ?|24
t|eˣ funksiýanyň önümi x·eˣ⁻¹-e deňdir.|-
#12
s|0-dan 1-e çenli x² funksiýanyň kesgitli integraly näçe?|1/3|1/2|1|2
s|Konusyň göwrümi haýsy formula bilen tapylýar?|πr²h/3|πr²h|πrl|2πr²h
s|Oýun kubjagazy taşlananda jübüt san düşmek ähtimallygy näçe?|1/2|1/6|1/3|2/3
s|(cos x)′ = ?|−sin x|sin x|cos x|−cos x
s|ln e = ?|1|0|e|10
w|3ˣ = 81 bolsa, x = ?|4
t|Önümi nola deň bolan nokatlar kritik nokatlar bolup biler.|+
s|(ln x)′ = ?|1/x|x|eˣ|ln x/x
w|2, 4, 6, 8, 10 sanlarynyň orta arifmetik bahasy näçe?|6
t|Ähtimallyk 1-den uly bolup biler.|-
''';
