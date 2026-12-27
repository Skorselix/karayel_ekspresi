# Karayel Ekspresi (Buharlı Tren) — 1914

Birinci Dünya Savaşı yıllarında makinistsin. Gündüz tehlikeli olduğu için yalnız gece,
fırtınada yol alıyorsun. Treni sür, kömür at, yolcuların evrakını
kontrol et, sipariş götür, hırsızla uğraş; sefer bitince evine git ve aileni geçindir.

## İndir ve oyna

Godot gerekmez.

- **Windows:** [KarayelEkspresi-Windows.zip](https://github.com/Skorselix/karayel_ekspresi/releases/latest/download/KarayelEkspresi-Windows.zip) → zip'i aç → `KarayelEkspresi.exe`.
  "Windows kişisel bilgisayarınızı korudu" derse **Ek bilgi → Yine de çalıştır**.
- **Mac:** [KarayelEkspresi-Mac.zip](https://github.com/Skorselix/karayel_ekspresi/releases/latest/download/KarayelEkspresi-Mac.zip) → zip'i aç → **Karayel Ekspresi**'ni
  Uygulamalar klasörüne sürükle ve aç. "Açılmadı" uyarısı çıkarsa kapat, **Sistem Ayarları → Gizlilik ve Güvenlik**
  sayfasının altındaki **Yine de Aç**'a bas. Bu yalnız ilk açılışta gerekir.

Uyarılar, oyunun ücretli bir geliştirici imzası olmadığı için çıkar.

**Güncelleme:** oyun açılırken yeni sürümü kendisi bulur; **Güncelle ve oyna**'ya basman yeter (yaklaşık 7 MB).
Kayıtların silinmez. Arkadaşlarınla oynarken herkes aynı sürümde olmalı.

## Yeni sürüm yayınlamak (oyunun sahibi için)

`main` dalına bir değişiklik yüklenince GitHub oyunu dener, Windows ve Mac sürümlerini hazırlar ve yayınlar.
Sürüm numarası kendiliğinden bir artar. Yüklerken yazdığın açıklama (commit mesajı) oyundaki güncelleme
ekranında "yenilikler" olarak görünür. Oyun hata verirse yayınlanmaz. İlerleme: depodaki **Actions** sekmesi.

## Godot'ta açmak

Godot 4 ile yapıldı; yayınlanan sürümler Godot 4.8 ile hazırlanır.

1. Bu depoyu indir (**Code → Download ZIP**) ve aç.
2. Godot'u aç → **Import** → `project.godot` dosyasını seç.
3. Çalıştır: Mac'te **Cmd + B**, Windows/Linux'ta **F5** (ya da sağ üstteki ▶).

Editörde 3D sahne boş görünür. Bu normal: her şey oyun çalışınca kodla kuruluyor.

## Arkadaşlarla oynamak (2–6 kişi, ücretsiz)

Herkes aynı trende: biri sürer, biri kömür atar, biri evrak bakar, biri mutfağa koşar. Para ortaktır.

**Odayı kuracak kişi (bir kez):** bilgisayarına ücretsiz `cloudflared` programını kurar.
Hesap, kart, modem ayarı gerekmez.

- Mac (Apple işlemci), Terminal'e tek satır:
  `cd ~/Downloads && curl -L -o cloudflared.tgz https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-darwin-arm64.tgz && tar -xzf cloudflared.tgz`
- Windows: Cloudflare'in indirme sayfasından `cloudflared.exe`; adı tam böyle olsun, İndirilenler'de kalsın.

**Oynarken:**

1. Oda sahibi: ana ekran → **Arkadaşlarla oyna** → adını yaz → **Odayı ben kuruyorum**.
   Birkaç saniyede oda kodu çıkar. **Kodu kopyala**, arkadaşlarına gönder.
2. Arkadaşlar: **Arkadaşlarla oyna** → ad ve kod → **Odaya katıl**. Onlara cloudflared gerekmez,
   yalnız bu oyunun **aynı sürümü** gerekir.
3. Oda sahibi **Yeni oyun** ya da **Devam et** der. Sonradan gelenler de katılabilir.

Bilmen gerekenler:

- Oyun oda sahibinin bilgisayarında döner. O kapatırsa oda kapanır. Kod her seferinde değişir.
- Kod yeni çıktıysa ilk denemede "ulaşılamadı" diyebilir; 10–20 saniye sonra yeniden dene.
- Aynı Wi-Fi'daysanız kod yerine oda ekranındaki adresi (192.168...) yazabilirsiniz.
- Arkadaşlarla oynarken gazete, rapor gibi sayfalar oyunu durdurmaz.
- Canı biten ölmez, **baygın** yatar. Bir arkadaşı ilk yardım yapana kadar kalkamaz: **2–4** ile çantayı
  eline al, ona bak, **sol tıkı 3 saniye basılı tut**. Herkes aynı anda baygınsa oyun biter.
- Sefer bitince herkes eve gelir. Hesap defterini oda sahibi doldurur; ötekiler deftere **bakabilir** ama değiştiremez.
  Kayıt oda sahibindedir.
- Cloudflare bu ücretsiz tüneli deneme amaçlı sunuyor, kesintisizlik sözü vermiyor.
  Arkadaş arasında oynamaya yeter; oyunu yayınlarsan kalıcı bir sunucu düşünmek gerekir.

## Kontroller

| Tuş | İşlev |
|---|---|
| W A S D / ok tuşları | Yürü |
| Shift | Koş |
| Fare | Etrafa bak |
| E veya sol tık | Kapı, kömür, ürün, interkom, gazete, yolcudan evrak isteme |
| 1 | Tabanca (sol tık ateş, **R** şarjör değiştir, yolcuya **E**: "Eller yukarı!") |
| 2 / 3 / 4 | Yanındaki eşyalar, aldığın sırayla: ilk yardım, cıvata, yedek parça, ampul, tahta (aynı tuş yerine koyar) |
| İlk yardım eldeyken | **Sağ tık basılı** kendine, **sol tık basılı** arkadaşına ya da yaralı yolcuya |
| 1 / 2 | Evrak bakarken: **GEÇEBİLİR** / **İNDİR** |
| C | Emir defteri (kurallar, yasak milletler, arananlar, mühürler, cezalar) |
| N | Gazete |
| B | Cepteki aranan ilanları (fotoğraflı) |
| L | Belindeki gaz lambası |
| X | Tabanca (1 ile aynı) |
| Q | Elindekini bırak: 2/3/4 ile aldığın eşya ve tepsi (depoya döner), koli, çuval, yangın tüpü |
| O | Grafik: Akıcı / Dengeli / Güzel |
| R / F | Gaz aç / kapat |
| T / G | Fren sık / bırak |
| H | Düdük, yalnız **lokomotif kabininde** (kısa bas: kısa, basılı tut: uzun). Durakta kapıları kapatır |
| V | Dışarıdan bak (tekerlek veya trackpad ile yakınlaş) |
| Tab | Yardım |
| Esc | Ayarlar: ses, grafik, ana ekrana dönüş |

R F T G yalnız lokomotifte, kömür vagonunda ve dış görünümde çalışır.
Gaz ve fren kollarına bakıp sol tık (artır) / sağ tık (azalt) da yapabilirsin.

## Bir gün nasıl geçer

1. **Haydarpaşa:** Yolcular önce valizlerini **valiz vagonuna** bırakır, sonra oturur. Binerken kontrol yok. İstersen perona inip ikmal yap.
2. **Yola çık:** Ocağa kömür at (kapağı aç → arkadan kömür al → ocağa at),
   kabindeki **düdük ipine tıkla** (ya da **H**): kapılar kapanır. **R** ile gaz ver; tren kımıldayınca yol süresi başlar.
3. **Evrak kontrolü:** Yolcular oturunca her birine bakıp **E**. Kimliği ve bileti
   incele, istersen soru sor, sonra **1** ya da **2**. İndirdiklerini sıradaki durakta jandarma alır.
4. **İzmit → Eskişehir → Haydarpaşa:** Duraklar arası yaklaşık 5 km. Her ayak için
   ilk gece 5 dakika 55 saniye var, her gece 4 sn kısalır (en az 5 dakika 5 saniye).
   Vagonları perona getirip durman yeter; biniş kapıları kendiliğinden açılır.
5. **Son durak:** Trenden in, istersen garın içindeki **Cer Atölyesi**'nde treni yükselt. Sonra peronda deponun ötesindeki **arabana** bin (**E**). Arkadaşların da binince eve gidilir.
6. **Ev:** Aileni dinle, masadaki **hesap defterini** aç, neyi ödeyeceğini seç, yat.

## Karşılaştırma

Evrak açıkken fareyle **iki bilgiye tıkla**, oyun uyuşup uyuşmadığını söyler. Üstte kırmızı
"UYUMSUZ" çıkarsa indir.

- **Yaş:** cep defterindeki bugünün tarihi → kimlikteki doğum yılı → yolcunun söylediği yaş.
- **Şehir:** kimlikteki memleket ↔ yolcunun anlattığı memleket (ya da tabiiyeti).
- **Fotoğraf:** fotoğraf ↔ ortadaki yolcunun yüzü.
- Aynı şekilde: adlar, durak ↔ söylediği durak, bilet tarihi ↔ bugün, tabiiyet ↔ mühür ya da
  yasak tebaalar, mesleği (1. soru) ↔ sohbeti (3. soru), sohbeti ↔ gazete.

Aynı soruyu istediğin kadar sorabilirsin; "Dedim ya!" der ama yine cevaplar.

## Evrakta neye bakılır

| Sorun | Ne zamandan beri |
|---|---|
| Kimliğin süresi geçmiş | 1. gün |
| Biletteki ad kimlikle tutmuyor | 1. gün |
| Bilet bugünün tarihini taşımıyor | 1. gün |
| Yasak (düşman) devlet tebaası | 1. gün |
| Fotoğraf yolcuyla tutmuyor (saç, bıyık, sakal, gözlük) | 2. gün |
| Bilet bu hatta ait değil | 2. gün |
| Casus: evrakı temiz, sözü tutmuyor | 1. gün |
| Valizinde ruhsatsız silah | 1. gün |
| Sahte mühür | 3. gün |
| Memleket tabiiyetle tutmuyor | 3. gün |
| Aranan şahıs | 1. gün |

Yedi millet var: Osmanlı, Almanya, Avusturya-Macaristan, Bulgaristan, İngiltere,
Fransa, Rusya. Kimin yasak olduğu savaşın gidişine göre değişir: **C** ile bak.

## Casusu yakalamak

Casusun evrakı kusursuzdur, ama söylediklerinden biri tutmaz:

- ineceğini söylediği durak biletinde yazandan farklıdır,
- söylediği yaş kimlikteki doğum yılına uymaz,
- kimlikteki memleketini yanlış anlatır,
- mesleğiyle (1. soru) sohbeti (3. soru) çelişir,
- savaş haberi o günkü gazeteyle çelişir (**N**).

Heyecanlı konuşan herkes casus değildir. Kaçırırsan durak raporunda ipucunu görürsün.

## Arananlar

Gece emrini dinleyince ilanlar interkomun altındaki **yazıcıdan** çıkar. **E** ile al, cebine
girer. **B** ile aç; yolcunun yüzüne bakarken de açık kalır. Bazı günler İzmit'ten sonra
üçüncü bir ilan gelir. Sahte adla gezebilirler: isme değil fotoğrafa güven.

1. **1** ile tabancanı çek, yolcuya bakıp **E**: "Eller yukarı!"
2. Teslim olursa 6 saniye içinde **E'yi basılı tut**: kelepçele. Silah çekerse vur.
3. Durakta iki jandarma vagona binip onu alır: **+25 kuruş**.

Kelepçelemezsen tren yola çıktıktan 80–150 saniye sonra bela çıkarır (istasyonda kimse bir şey yapmaz):

| Aranan | Ne yapar |
|---|---|
| Seri katil | Yolcuları yaralamaya başlar, sana da nişan alır. İki isabet ister (+20) |
| Hırsız | Depoya gidip bir rafı soyar |
| Düşman ajanı | Sigortaları indirir, makineyi bozar |
| Savaş kaçağı | İmdat frenini çekip trenden atlar (ceza 8) |

## Sigortalar

Kabinin arka duvarında sekiz sigorta var; her birine bakıp **E**:

| Sigorta | Kapalıysa |
|---|---|
| FENER | Yol karanlık; 40 km/sa üstünde uzun süre gidersen 5 kuruş ceza |
| SİLECEK | Ön camları yağmur kaplar |
| KABİN | Lokomotif kabini kararır |
| VAGON 1, VAGON 2, VIP, BAR | O vagonda evrak okunmaz |
| VALİZ | Valiz vagonu kararır |
| PERSONEL | Mutfak kararır, tost makinesi ve **buzdolabı** çalışmaz |
| DEPO | Depo kararır |

Sigortalar yalnız jeneratör zayıflayınca atar; panelden geri kaldır.

## Jeneratör

Sigorta panosunun altında; gücünü ocaktan alır, üstündeki ekranda yazar.

| Ocaktaki kömür | Elektrik |
|---|---|
| %50 ve üstü | GÜÇ TAMAM: hiçbir sigorta atmaz |
| %50 – %20 | DÜŞÜK GÜÇ: arada sigorta atar, %20'ye yaklaştıkça sıklaşır, ışıklar kısılır |
| %20 ve altı | GÜÇ YOK: bütün trende elektrik kesilir |

## Buhar basıncı ve cıvatalar

Göstergede yeşil bölge **8–12 bar**. Ocağı **%50–80** arasında tutarsan yeşilde kalır.

- 12'yi geçince kırmızıdır: gösterge panosundaki kırmızı çarka (**BUHAR VANASI**)
  bakıp **E'yi basılı tut**.
- Kırmızıda 3 saniye kalırsa kazandan rastgele bir **cıvata atar**, sonra her 4 saniyede bir
  tane daha (en çok 4). Buhar kaçar, basınç ve çekiş düşer; dört cıvatada tren yürümez.
- Depodan cıvata al (cebe 4 tane), kabinin **sol ön kapısından** geçide çık, buhar çıkan yere
  bakıp **E**: cıvatayı deliğe koy, anahtarla döndürerek sık. Hepsi takılınca her şey normale döner.

## Arıza lambaları ve hız saati

Basınç saatinin üstündeki panoda arıza yapabilecek her yer için bir lamba var: fener, makine, silindir,
tampon, fren, jeneratör, kazan, iki buhar borusu, kavramalar, mutfak ve camlar. Hepsi sönüktür. Bir yerde arıza
olunca onun lambası kırmızı yanar, tamir edince söner. Gaz kolunun sağındaki saat trenin hızını gösterir.

Tren bir engele çarpınca ya da hasar alınca vagonlar sarsılır ve çarpma sesi duyulur.

## Vagon araları ve kavrama

Vagonların arası açıktır: kapıyı aç, korkuluklu geçide çık, karşı vagonun kapısını aç.
Her geçitte dört **kavrama cıvatası** var:

- Yolda arada bir gevşer (kabinde o kavramanın lambası yanar, cıvatanın üstünde ünlem çıkar). Bakıp **E**: anahtarla sıkarsın.
- İki dakikaya yakın ilgilenmezsen düşer. Cebindeki cıvatadan yenisini tak.
- Dördü de düşerse **arkadaki vagonlar kopar**. İki taraf da kendi fren yapıp durur. Yönü **GERİ**
  yap, yavaşça yanaş, tamponlar değince cıvataları tak. Bir cıvata bile takılsa tren yeniden
  tek parçadır, ama dördünü de tak. Çok hızlı yanaşırsan hasar alırsın.
- Kopan tarafta kaldıysan geçitteki **E** ile raylardan yürüyüp öne geçersin.
- Vagonlar kopukken durağa girilmez.

## Koltuklar

Makinist taburesine ve harita masasındaki sandalyeye bakıp **E**: oturursun. Kollar ve harita
oturarak da kullanılır. Kalkmak için yürü.

## Hasar ve tamir

Ekranda arıza yazısı çıkmaz: kabindeki **arıza lambalarına** bak, yanan yere git, üstünde ünlem görürsün.
**E** ile o parçanın küçük tamir oyunu açılır. Cebinde yedek parça varsa iş kısalır.

| Yer | Ne yaparsın |
|---|---|
| Kazan ve kavrama cıvataları | Cıvatayı deliğe koy, anahtarı saat yönünde çevir |
| Lokomotif makinesi | Dişlileri uyan millere tak, kolu çevir |
| Silindir | Yeni segmanı pistona tak, buharı yeşilde tut |
| Tampon | İbre yeşildeyken eziklere vur |
| Fren borusu | Kopan hortumları aynı renge bağla, kelepçeyi sık |
| Jeneratör | Aşınmış fırçaları at, yenilerini tak, ipi çek |
| Buhar boruları | Alevle çatlağı yavaşça izle |
| Mutfak aletleri | Vidaları sök, rezistansı değiştir, vidaları tak |
| Kırık cam | Tahtaları yerleştir, çivileri çak |

**Büyük fenerin ampulü** ara sıra patlar (2. günden itibaren, seyrek). Depodan ampul al,
geçitten buruna git, fenere **E**: vidaları tıkla, camı sağa sürükle, yanık ampulü kovaya at,
yenisini tak, camı kapat, vidaları sık.

## Kasa, kota ve ikmal

Trenin kendi parası depo vagonundaki **kasada** durur. Her sabah içine **30 kuruş** avans konur.

- Aldığın mal, kömür ve hamal parası kasadan ödenir. Yolculara sattığın her şeyin parası kasaya girer; bahşiş senindir.
- Sefer sonunda kasada **kota** kadar para olmalı: ilk gün 40 kuruş, her gün 3 fazlası (en çok 80).
  Eksik kalan **maaşından kesilir**, artanı trende birikir: onunla yükseltme alırsın.

Depoda üç katlı raflar var; her kutunun üstünde resmi ve adedi yazar. Mal ve tenderdeki kömür
gerçekten azalır, biter. Peron deposundaki levhalarda fiyatı ve trende o maldan kaç tane kaldığı yazar
("TRENDE 3/6"). Duraklarda iki yolun var:

- **Hamal:** Perondaki hamala bakıp **E**. Kasadaki para neye yeterse onu gözünün önünde yükler.
- **Kendin al:** Peron deposundan koli (en çok 3) ya da paletten bir kömür çuvalı al. Koliyi depo vagonundaki rafa
  (kaşar, et ve sütlü malları personel vagonundaki dolaba, şişeleri bar vagonuna), çuvalı tenderdeki kömüre bakıp **E** ile boşalt.
  Şarjör, ilk yardım, cıvata, parça, ampul ve tahta önce üstüne girer. Tabanca dahil en çok **4 çeşit** eşya
  taşırsın. Yer açmak için birini eline alıp **Q** ile bırak.

Hazır olunca kabinde düdüğü çal: kapılar kapanır. Perondayken, hamallar ya da ustalar çalışırken kapanmaz.

**Bekleme süresi:** duraklarda 1 dakika, ilk kalkışta 80 saniye. Yolcular binince solda geri sayar,
tren kımıldayana kadar işler (Cer Atölyesi'ndeyken durur). Geçersen
6 kuruş ceza yersin, sonra her 45 saniyede bir 6 kuruş daha.
Yolda kömürün tamamen biterse 10 kuruşa yardım gelir.

## Haydarpaşa ve Cer Atölyesi

Haydarpaşa garının içine girebilirsin: bekleme salonu ve yanında **Cer Atölyesi** (demiryollarında lokomotif ve
vagonların bakıldığı atölyenin o zamanki adı). Başustanın masasına bakıp **E**: katalog açılır. Atölye sefer
başlamadan ve sefer bitince çalışır; para trenin kasasından çıkar.

| Yükseltme | Kuruş | Ne sağlar |
|---|---|---|
| Buzdolabı | 25 | Et ve sütlü mallar; kaşar yeri 3'ten 6'ya |
| Izgara | 30 | Izgara köfte, hamburger (buzdolabı ister) |
| Döner tezgâhı | 45 | Döner (buzdolabı ister) |
| Kebap mangalı | 40 | Şiş kebap (buzdolabı ister) |
| Tatlı tezgâhı | 35 | Baklava, buzdolabıyla sütlaç |
| Kızdırıcılı kazan | 40 | %20 fazla çekiş, %20 az kömür |
| Westinghouse havalı fren | 30 | %40 güçlü fren |
| Yüksek tender | 25 | 300 kg kömür |
| Kadife koltuklar | 30 | Siparişler %30 daha uzun bekler |
| Çelik levhalar | 35 | Pusuda camlar ve yolcular yarı yarıya az vurulur |
| Geniş raflar | 25 | Her maldan yarısı kadar fazla durur |
| VIP salonu | 90 | Zengin yolcular |
| Bar vagonu | 75 | İçki ve kokteyl (VIP salonu ister) |

Ustalar trene gelir, takar, gider. **Yeni vagonu** yan hattan buharlı vinç getirip trenin arkasına indirir;
sen gidip kavramanın **dört cıvatasını** sıkınca trene eklenir.

## VIP ve bar

Zenginler silindir şapkalıdır, yalnız VIP salonuna ve bara oturur. Havyar, çikolata, puro, içki ve pahalı
yemekler ister; yemeğe bir buçuk kat öderler. Evrakları herkesinki gibi kontrol edilir.

**Bar:** tezgâha bakıp **E**, içkiyi seç (istenenler işaretlidir). Şişeye basılı tut, çizgiye gelince bırak;
taşırırsan baştan. Bazısını çalkalamak, bazısını kaşıkla karıştırmak gerekir. Şişeler peron deposundan alınır.

## Valizler

Valiz vagonu yolcu vagonlarının hemen arkasındadır. Bir valize bakıp **E**: içindekileri kenara sürükle, dibine bak.

- **Ruhsatsız silah:** sahibini bul, evrakına bak, "Valizindeki ne?" diye sor, sonra **İNDİR**.
- **Ruhsatlı silah:** adı kimliğiyle tutuyorsa suçu yok.
- **Gizli belge:** casusların valizinden çıkar, bulunca ikramiye alırsın.

Bir şey bulursan sahibinin üstünde **VALİZ!** yazar.

## Harita masası ve telsiz

Kabindeki masada canlı harita var: trenin yeri, ana hat (A2001 … A2021) ve sapmalar
(B2001 … B2006). Masaya **E** ile otur; gireceğin sapmayı **1 / 2** ile ya da tıklayarak **işaretle**.

İşaretlemek makası çevirmez. Makas kolunun yanında treni durdur, burundaki merdivenden in (**E**),
kola bakıp **E'yi basılı tut**, sonra trene bin. Sağ üstte makasa kaç metre kaldığı yazar.

Telsiz cızırdayıp sağda **TELSİZ** simgesi çıkınca cevap ver. Merkez ilerideki sorunu ve
hangi sapmaya gireceğini söyler. Cevap vermezsen haberin olmaz.

| Sorun | Ne yapmalı | Yapmazsan |
|---|---|---|
| Kütük | Makası elle çevir, sapmaya gir. Ya da önünde yavaşça dur, burundan elle temizle | Hızlı çarparsan ağır hasar |
| Heyelan | Sapması yok: önünde yavaşça dur, burundan elle temizle | Hızlı çarparsan ağır hasar |
| Yıkık köprü | Mutlaka sapmaya gir | Tren uçurumun kenarından çekilir, ağır hasar ve masraf |
| Haydut pususu | Sapmaya gir | Yolu söküp treni durdurur, depoyu soyarlar; sonra rayı sen onarırsın |
| Raylarda buz | Sapması yok: 35 km/sa altında geç | Tren kayar, hasar alır |
| Hava saldırısı ihtimali | Sapmaya gir; ana hattaki bombaları uzaktan duyarsın. Giremezsen ışıkları söndür, "Sıkı tutunun" de | Yakına bomba düşer, isabet ederse arıza çıkar ve camlar kırılır |

Bunların hiçbiri tek başına oyunu bitirmez.

## Pusu, karartma ve megafon

Kabinde sağ önde bir **mikrofon**, her vagonda bir **megafon** var. Mikrofona **E**:
1 "Yere yatın", 2 "Sıkı tutunun", 3 "Tehlike geçti".

Bazı ayaklarda habersiz **pusuya** düşersin (ilk gece İzmit–Eskişehir arasında mutlaka). İlk uyarıdan ateşe kadar
yalnız **13 saniyen** var, sonraki günler 9'a iner:

1. Arka duvardaki panodan **yanan bütün ışıkları** söndür.
2. Mikrofondan **"Yere yatın"** de. Demezsen yolcular yaralanabilir.
3. O ray bloğu bitene kadar ışık yakma; tek lamba yakarsan yeniden ateş ederler.
4. Bitince ışıkları aç ve **"Tehlike geçti"** de. Kimse yaralanmadıysa 5 kuruş ikramiye alırsın.

Tehlike yokken "Yere yatın" dersen 2 kuruş ceza yersin.

**Kırık camlar:** kurşun ve bomba camları kırar. Yolcular üşümeye başlar, kapatmazsan 3 kuruş ceza gelir ve
45 saniyede bir tekrarlar. Depodan **tahta** al, kırık cama bakıp **E**: tahtaları çak.

## Can ve ilk yardım

Kurşun yersen canın gider ve **kanamaya** başlarsın. Depodan ilk yardım çantası al
(cebe 2 tane), **2** ile eline al, **sağ tıkı basılı tut**. Sarmazsan kan kaybından ölürsün.

Vurulan yolcu yere düşer, 110 saniyesi vardır. Çanta elindeyken başına git, **sol tıkı 3 saniye basılı
tut**: kurtulur (+4). Geç kalırsan ölür (ceza 8).

## Personel vagonu

Valiz vagonuyla depo arasındadır. İlk gün ocak, fırın, tost makinesi ve kaşar için bir **tel dolap** vardır;
ötekiler Cer Atölyesi'nden alınır.

1. Malzemeyi al: çay, kahve, simit hamuru, ekmek, baklava tepsisi depoda; kaşar, et, süt dolapta.
2. Yerine koy: çay ve kahve **ocağa**, tost **tost makinesine**, simit ve baklava tepsisi **fırına** (aynı anda 3 tane).
3. Pişince 24 saniye içinde al, yolcuya götür. Durumu aletin üstünde yazar.

| Yemek | Nasıl | Kuruş |
|---|---|---|
| Izgara köfte | Izgarada bir yüzü pişince **E** ile çevir | 9 |
| Hamburger | Hazırlık tahtasına önce ekmek, sonra pişmiş köfte | 15 |
| Döner | Eti şişe tak; pişince tepside ekmek varken **E** ile kes (bir etten 4 porsiyon) | 13 |
| Şiş kebap | Mangalda, köfte gibi çevrilir | 17 |
| Baklava | Tepsiyi fırında pişir, tatlı tezgâhında şerbetini çeksin | 14 |
| Sütlaç | Tatlı tezgâhındaki ocakta | 11 |

**Buzdolabı** PERSONEL sigortasından beslenir. 85 saniye elektriksiz kalırsa içindekiler bozulur.

Unutursan yanmaya başlar, 12 saniye sonra **yangın** çıkar: zil çalar, kabinde MUTFAK lambası yanar.
Vagonun ön kapısının yanındaki **yangın tüpünü** al (**E**), alevlere bakıp **sol tıkı basılı tut**.
Yangını söndürsen de yanan alet **bozuk** kalır: bakıp **E** ile tamir et.
Yangın %100 olursa bütün tren yanar ve oyun biter (yaklaşık 50 saniye).

## Cezalar

| Durum | Kuruş |
|---|---|
| Evrakına bakılmayan yolcu | 4 (evrakı bozuksa +6) |
| Bozuk evraka "geçebilir" demek | 10 |
| Düzgün yolcuyu indirmek | 8 |
| Durağı geçmek | 15 |
| Durağa geç varmak | gecikmeye göre 5–25 |
| Durakta fazla beklemek | 6, sonra her 45 sn'de 6 |
| Yarası sarılmayıp ölen her yolcu | 8 |
| Mutfakta yangın çıkması | 8 |
| Kırık camlı vagonda üşüyen yolcular | 3, sonra her 45 sn'de 3 |
| Boş yere "Yere yatın" demek | 2 |
| Aranmayan yolcuya silah doğrultmak | 5 |
| İnterkoma 2 dakika cevap vermemek | 4 |
| Depodan mal çalınması | 10 |
| Silahsız hırsızı vurmak | 25 |
| Suçsuz yolcuyu vurmak | 50 (ikincisinde Divan-ı Harp: oyun biter) |

İndirdiğin her bozuk evrak +3 kuruş.

## İnterkom ve gazete

İnterkom lokomotif kabininin sol duvarında. Lambası yanıp zili çalınca gidip **E**:
genel merkezden gece emri, arananlar ve yeni talimatlar gelir.

Gazete kabindeki rafta (ya da **N**). Duraklarda ilave haberler gelir; savaşın
gidişatını oradan öğrenirsin.

## Tabanca, silahlılar, hırsız

- Bazı sorunlu yolcular "İNDİR" deyince **silah çeker** ve 1,8 saniye sonra ateş
  etmeye başlar. **1**, nişan al, sol tık. Hareket edersen ya da koltukların arkasına geçersen daha zor vurur.
- İkinci günden itibaren bazı seferlerde ayrıca bir **hırsız** arka balkondan depoya girer.
  "Tıkırtı" uyarısını duyunca en arka vagona git ve **E** ile yakala.
  Tabancan elindeyse teslim olma ihtimali artar, ama silah çekebilir de.
- **Mermi:** şarjör 6 mermi alır, yanında en çok 3 yedek şarjör taşırsın. Güne bir yedekle başlarsın.
  Yenisi depoda arkadaki tezgâhın üstünde, bir de peron deposunda. Mermi bitince kendisi doldurur; **R** ile de olur.
- Durakta da ateş edebilirsin, ama suçsuz birini vurursan cezası aynı. Durakta silah çeken yolcuyu
  2 saniye içinde **jandarma vurur**.

## Sefer

- Durağı geçtiysen: tren dururken **YÖN** kolunu değiştirip geri gel.
- Kabinde değilken vagonlardaki **imdat freni** ile treni durdurabilirsin.
- Geçmesine izin verdiğin yolcular, tren **ilerlerken** sipariş verir. Götürmezsen ceza yok; götürürsen para,
  çabuk götürürsen bahşiş kazanırsın. Siparişi bekleyen yolcunun evrakına da bakabilirsin.

## Ev ve aile

Eşin Emine, kızların Elif ve Zehra, kayınvaliden Hatice Hanım.

Her akşam kira, erzak, yakacak, fatura, hasta varsa ilaç ve aileden birinin bir
isteği vardır. Maaşın tam olarak kira, erzak, yakacak
ve faturaya yeter. İlaç, istekler ve cezalar bahşişten ve ikramiyelerden çıkar.
Masraflar her gün biraz artar; kışın yakacak pahalanır. Soğuk ya da
aç geçen geceler hastalık getirir.

**Oyun şunlarda biter:** 3 gün üst üste açlık, 3 kez üst üste ödenmeyen kira,
birinin ilaçsızlıktan ağırlaşması, canının bitmesi, iki suçsuzu vurmak ya da
söndürülemeyen yangın.

Kampanya 10 gün sürer (Kasım 1914 – Ekim 1918).

## Oyun kasıyorsa

**O** tuşuyla (ya da ana ekrandan) grafiği **Akıcı** yap; o anki FPS de ekranda yazar.
Oyun üç saniye üst üste 45 FPS altında kalırsa 3D çözünürlüğü kendiliğinden düşürür.

## Kayıt

Oyun her günün **başında** kendiliğinden kaydedilir. Gün ortasında ya da evdeyken
çıkarsan o gün baştan oynanır. Ana ekranda **Devam et** ile sürdürürsün.

## Değiştirmek istersen

| Ne | Nerede |
|---|---|
| Sefer süresi, kasa, kota, ceza miktarları | `scripts/day.gd` en üstteki sabitler |
| Pusu ihtimali ve süresi, bombalar, üşüme | `scripts/war.gd` en üstteki sabitler |
| Yükseltmelerin fiyatı ve açıklaması | `scripts/upgrades.gd` |
| Kokteyl tarifleri, hangi malın ne istediği | `scripts/goods.gd` → `DRINKS`, `NEEDS` |
| Haydarpaşa garı, ustalar, vinç | `scripts/workshop.gd` |
| Tamir oyunları | `scripts/repair_ui.gd` |
| Valizde silah ihtimali | `scripts/papers.gd` → `WEAPON_CHANCE`, `PERMIT_CHANCE` |
| Malların alış fiyatı | `scripts/goods.gd` → `COST` |
| Sorunlu yolcu ve casus oranı | `scripts/papers.gd` → `PROBLEM_CHANCE`, `SPY_SHARE` |
| Yolcuların sözleri, casus ipuçları, trenin adı | `scripts/talk.gd` |
| Yanma süresi, yangın hızı, tüp gücü | `scripts/kitchen.gd` en üstteki sabitler |
| Sis, yağmur, şimşek sıklığı | `scripts/weather.gd` en üstteki sabitler |
| Sigorta, cıvata, ampul sıklığı | `scripts/faults.gd` en üstteki sabitler |
| Yol olaylarının sıklığı, telsiz sesinin şiddeti | `scripts/roads.gd` → `CHANCE`, `SOUND_DB` |
| Kömür fiyatı, çuval ağırlığı | `scripts/depot.gd` en üstteki sabitler |
| Raflardaki mallar ve adetleri | `scripts/goods.gd` → `SHELVES` |
| Kavrama cıvatalarının gevşeme sıklığı | `scripts/faults.gd` → `JOINT_EVERY`, `JOINT_DROP` |
| Seslerin yüksekliği | `scripts/sounds.gd` en üstteki `..._DB` değerleri |
| Durakta bekleme süresi ve cezası | `scripts/day.gd` → `WAIT_TIME`, `FIRST_WAIT`, `FINE_WAIT` |
| Kaç çeşit eşya taşınır | `scripts/player.gd` → `BAG` |
| Çarpınca sarsılma süresi | `scripts/train.gd` → `SHAKE_TIME` |
| Kapıların açılma süresi | `scripts/train.gd` → `DOOR_TIME`  |
| Oda, bağlantı | `scripts/net.gd` |
| Ses dosyaları | `sesler` klasörü (`lokomotif.ogg` değişirse `sounds.gd` içindeki `CHUFFS` anları da değişmeli) |
| Gazete fotoğrafları | `resimler/gun1.png` … `gun10.png` (yerine kendi resmini koyabilirsin) |
| Pişme süreleri, fiyatlar | `scripts/goods.gd` |
| Günler, yolcu sayısı, manşetler, emirler, isimler | `scripts/data.gd` |
| Maaş, pahalılık, aile istekleri, masraflar | `scripts/state.gd` |
| Hırsız süresi, silaha tepki süresi | `scripts/events.gd` en üstteki sabitler |
| Mermi, başlangıç şarjörü | `scripts/player.gd` → `AMMO`, `START_CLIPS` |
| Kömür tüketimi, tren gücü | `scripts/train.gd` en üstteki sabitler |
| Sipariş sıklığı ve sabrı | `scripts/orders.gd` en üstteki sabitler |
| Hattın uzunluğu, durak adları | `scripts/track.gd` en üstteki sabitler |

Tarih, haberler ve evraklar oyun için sadeleştirilmiş ve kurgulanmıştır.
