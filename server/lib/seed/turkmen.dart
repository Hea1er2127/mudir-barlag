const turkmenSeed = r'''
#3
s|Türkmen elipbiýinde näçe harp bar?|30|28|32|26
s|Haýsy harp çekimli?|ä|b|ç|ň
s|Haýsy harp çekimsiz?|ž|ö|ü|y
s|"Kitap" sözünde näçe bogun bar?|2|1|3|4
s|Adam atlary nähili harp bilen başlanýar?|baş harp bilen|setir harp bilen|islendik harp bilen|san bilen
s|Sözlemiň ahyrynda sorag bolsa, nähili belgi goýulýar?|sorag belgisi|nokat|otur|dyrnak
t|"Alma" sözünde iki bogun bar.|+
s|Haýsy söz predmeti aňladýar?|stol|ylgamak|gyzyl|çalt
w|"Gül" sözüniň köplük görnüşini ýazyň.|güller
t|Şäher atlary setir harp bilen ýazylýar.|-
#4
s|"Uly" sözüniň garşylykly manylysy haýsy?|kiçi|beýik|giň|uzyn
s|"Gözel" sözüniň manydaşy haýsy?|owadan|erbet|kiçi|sowuk
s|Predmeti aňladýan söz toparyna näme diýilýär?|at|sypat|işlik|san
s|Hereketi aňladýan söz toparyna näme diýilýär?|işlik|at|sypat|hal
s|Predmetiň alamatyny aňladýan söz toparyna näme diýilýär?|sypat|at|san|işlik
s|Haýsy söz işlik?|okamak|kitap|mekdep|akyllam
w|"Mekdep" sözüniň köplük görnüşini ýazyň.|mekdepler
t|"Bäş" sözi sandyr.|+
s|Sözlemde "kim? näme?" soraglaryna jogap berýän agza haýsy?|eýe|habar|doldurgyç|aýyrgyç
t|"Gyzyl" sözi işlikdir.|-
#5
s|Türkmen dilinde näçe düşüm bar?|6|4|7|5
s|"Mekdebiň" sözi haýsy düşümde?|eýelik|baş|ýöneliş|çykyş
s|"Mekdebe" sözi haýsy düşümde?|ýöneliş|eýelik|ýeňiş|çykyş
s|"Mekdepden" sözi haýsy düşümde?|çykyş|wagt-orun|ýöneliş|baş
s|"Mekdepde" sözi haýsy düşümde?|wagt-orun|çykyş|ýeňiş|eýelik
s|"Kitaby okadym" sözlemindäki "kitaby" haýsy düşümde?|ýeňiş|baş|eýelik|ýöneliş
s|Manylary garşylykly sözlere näme diýilýär?|antonim|sinonim|omonim|frazeologizm
s|Manylary ýakyn sözlere näme diýilýär?|sinonim|antonim|omonim|neologizm
t|Baş düşümdäki sözde düşüm goşulmasy bolmaýar.|+
w|Ýazylyşy birmeňzeş, manysy dürli sözlere näme diýilýär?|omonim|omonimler
#6
s|Haýsy söz çalyşma?|biz|bäş|owadan|ýazmak
s|"Onunjy" sözi nähili san?|tertip san|mukdar san|toplaýyş san|paý san
s|"Men, sen, ol" nähili çalyşmalar?|at çalyşmalary|görkezme çalyşmalary|sorag çalyşmalary|bellisizlik çalyşmalary
s|"Kim? Näme?" nähili çalyşmalar?|sorag çalyşmalary|at çalyşmalary|görkezme çalyşmalary|ýokluk çalyşmalary
s|"Iň uly" birikmesi sypatyň haýsy derejesi?|artyklyk|adaty|deňeşdirme|kiçeltme
w|"Onluk" sözüniň düýp sözi haýsy?|on
s|Haýsy söz ýasama söz?|balykçy|balyk|daş|suw
t|"Daşlyk" sözünde söz ýasaýjy goşulma bar.|+
s|Haýsy söz goşma söz?|Aşgabat|kitaplar|mekdebiň|okady
t|San söz toparyna hereketi aňladýan sözler girýär.|-
#7
s|"Ýazdym" işligi haýsy zamanda?|öten|häzirki|geljek|buýruk
s|"Ýazaryn" işligi haýsy zamanda?|geljek|öten|häzirki|häzirki-öten
s|"Ýazýaryn" işligi haýsy zamanda?|häzirki|öten|geljek|öňki öten
s|"Tiz ylgady" sözlemindäki "tiz" haýsy söz topary?|hal|sypat|at|san
s|Haýsy söz sözsoňy?|üçin|we|emma|wah
s|Haýsy söz baglaýjy?|emma|üçin|örän|how
s|Haýsy söz ümlük?|wah|bilen|we|diýseň
t|"Okamak" işligiň nämälim formasydyr.|+
s|"Ýazma!" işligi haýsy formada?|ýokluk buýruk|barlyk buýruk|şert|hökmanlyk
w|"Gel" işliginiň ýokluk görnüşini ýazyň.|gelme
#8
s|Sözlemiň baş agzalary haýsylar?|eýe we habar|doldurgyç we aýyrgyç|hal we doldurgyç|eýe we aýyrgyç
s|Aýyrgyç haýsy soraga jogap berýär?|nähili? haýsy?|kimi? nämäni?|nirede? haçan?|näme etdi?
s|Doldurgyç haýsy soraga jogap berýär?|kimi? nämäni?|nähili?|haçan?|näme etdi?
s|"Ýaz geldi." sözleminde habar haýsy?|geldi|ýaz|ikisi hem|habar ýok
s|"Biz düýn kino gördük." sözleminde wagt halyny tapyň.|düýn|biz|kino|gördük
t|Diňe baş agzalardan ybarat sözleme ýaýraw däl sözlem diýilýär.|+
t|Habar hemişe sözlemiň başynda gelýär.|-
s|Deňdeş agzalaryň arasynda köplenç haýsy belgi goýulýar?|otur|nokat|sorag belgisi|ýaý
s|Ýüzlenme sözlemde nähili belgi bilen bölünýär?|otur bilen|nokat bilen|çyzyk bilen|iki nokat bilen
w|"Aman kitap okaýar." sözleminde eýe haýsy söz?|Aman
#9
s|Iki we ondan köp ýönekeý sözlemden durýan sözlem näme?|goşma sözlem|ýönekeý sözlem|ýaýraw sözlem|atlyk sözlem
s|Baglaýjysyz ýa-da deň hukukly bölekli goşma sözleme näme diýilýär?|deňdeş goşma sözlem|eýerjeň goşma sözlem|ýönekeý sözlem|giriş sözlem
s|Baş we eýerjeň bölekli sözlem näme?|eýerjeňli goşma sözlem|deňdeş goşma sözlem|ýaýraw sözlem|ýönekeý sözlem
s|Başga biriniň sözüni üýtgetmän bermek näme?|göni gepleşik|ýan gepleşik|giriş söz|ýüzlenme
t|Göni gepleşik dyrnak içinde ýazylyp bilner.|+
s|"Elbetde" sözi sözlemde köplenç näme bolýar?|giriş söz|eýe|habar|doldurgyç
s|Türkmen dilindäki sazlaşyk kanuny nämä degişli?|sesleriň ýogynlyk-inçelik laýyklygyna|sözlemdäki söz tertibine|dyngy belgilerine|sözüň manysyna
t|Türkmen dili türki diller maşgalasyna girýär.|+
s|Türkmen dili türki dilleriň haýsy toparyna degişli?|oguz|gypjak|karluk|bulgar
w|Sözleriň manylaryny öwrenýän dil biliminiň bölümi näme?|leksikologiýa|semantika
#10
s|Sesleri öwrenýän bölüm haýsy?|fonetika|morfologiýa|sintaksis|leksika
s|Söz toparlaryny öwrenýän bölüm haýsy?|morfologiýa|fonetika|sintaksis|orfoepiýa
s|Sözlemi we söz düzümini öwrenýän bölüm haýsy?|sintaksis|morfologiýa|leksikologiýa|grafika
s|Dogry ýazuw düzgünleri nähili atlandyrylýar?|orfografiýa|orfoepiýa|punktuasiýa|fonetika
s|Dogry aýdylyş düzgünleri nämä degişli?|orfoepiýa|orfografiýa|punktuasiýa|sintaksis
s|Durnukly söz düzümine näme diýilýär?|frazeologizm|omonim|termin|dialekt
s|Belli bir ýerde ulanylýan sözler nähili atlandyrylýar?|dialekt sözler|neologizmler|arhaizmler|terminler
t|Arhaizm köneleşen sözdür.|+
s|Täze döreän sözler näme?|neologizmler|arhaizmler|dialektizmler|antonimler
t|Punktuasiýa sesleri öwrenýär.|-
#11
s|Resmi resminamalarda haýsy stil ulanylýar?|resmi iş stili|çeper stil|gepleşik stili|publisistik stil
s|Gazet-žurnallarda köplenç haýsy stil ulanylýar?|publisistik|ylmy|gepleşik|resmi iş
s|Ylmy işlerde haýsy stil ulanylýar?|ylmy|çeper|gepleşik|publisistik
s|Romanlarda haýsy stil ulanylýar?|çeper|ylmy|resmi|resmi iş
s|Adaty durmuşda dost-ýarlar bilen haýsy stilde geplenýär?|gepleşik|ylmy|resmi iş|publisistik
t|Arza resmi iş stiline degişli.|+
s|Metafora näme?|meňzeşlik esasynda göçme many|sesleriň gaýtalanmagy|garşylykly sözler|köneleşen söz
s|"Arslan ýaly batyr" bu haýsy çeper serişde?|deňeşdirme|metafora|janlandyrma|ulaltma
s|Jansyz zada adam häsiýetini bermek näme?|janlandyrma|deňeşdirme|epitet|antiteza
w|Predmeti çeper häsiýetlendirýän aýyrgyja näme diýilýär?|epitet
#12
s|Magtymguly türkmen edebi diliniň ösüşine uly goşant goşdy. Ol haýsy asyrda ýaşady?|XVIII|XV|XX|XII
s|Häzirki türkmen ýazuwy haýsy elipbiýe esaslanýar?|latyn|arap|kiril|grek
s|Häzirki latyn esasly türkmen elipbiýi haýsy onýyllykda kabul edildi?|1990-njy ýyllar|1920-nji ýyllar|1940-njy ýyllar|2010-njy ýyllar
t|1940-2000-nji ýyllar aralygynda türkmen ýazuwynda kiril elipbiýi ulanyldy.|+
s|Sözüň asyl manysy näme?|göni many|göçme many|omonimlik|stil manysy
s|Çykyş sözi taýýarlanylanda ilki näme kesgitlenýär?|tema we maksat|netije|dyngy belgileri|sözlemiň sany
s|Tekstiň esasy bölekleri haýsylar?|giriş, esasy bölüm, netije|eýe, habar, doldurgyç|bogun, ses, harp|at, sypat, işlik
t|Sitata dyrnaksyz hem çeşmesiz getirilmeli.|-
s|Haýsy sözlemde dyngy belgisi dogry?|Watan, seni söýýärin!|Watan seni, söýýärin!|Watan seni söýýärin,!|, Watan seni söýýärin
w|"Ylym" sözünde näçe bogun bar? (san bilen)|2
''';
