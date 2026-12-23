#!/usr/bin/env python3
"""Ordnet Bildbegriffe der Vision-Bibliothek (VNClassifyImageRequest) Lebensmitteln zu und schreibt photo_labels.json.

Alle Begriffe stammen aus tools/data/vision_begriffe.txt, der vollständigen Liste von Apple (1303 Begriffe, macOS 15.8).
Die Beziehungen sind an echten Fotos abgelesen: Vision meldet einen Oberbegriff immer mindestens so sicher wie den
Unterbegriff, ohne dass er etwas Neues sagt.

Aufruf: python3 tools/build_photo_labels.py
"""
import json, os, sqlite3, sys
H = os.path.dirname(os.path.abspath(__file__))

# Begriffe | Lebensmittel | übliche Menge in g | 2 = konkret, 1 = Sammelbegriff, 0 = Garnitur | andere Sorten zur Auswahl
T = """
almond | Mandeln | 25 | 2 | Mandeln, geröstet
apple | Apfel | 150 | 2 | Birne; Apfelmus, ungezuckert
apricot | Aprikose | 90 | 2 | Pfirsich; Aprikosen, getrocknet
artichoke | Artischocke, gekocht | 120 | 2
arugula | Rucola | 30 | 2
asparagus | Spargel, gekocht | 200 | 2 | Spargel, roh
avocado | Avocado | 80 | 2 | Guacamole
bacon | Frühstücksspeck | 30 | 2 | Bauchspeck; Schinkenspeck
bagel | Brötchen | 60 | 2 | Sesambrötchen; Mehrkornbrötchen; Vollkornbrötchen; Laugenbrezel
baklava | Baklava | 50 | 2
banana | Banane | 120 | 2
bean | Kidneybohnen, Dose | 120 | 1 | Weiße Bohnen in Tomatensoße; Grüne Bohnen, gekocht; Chili con carne, einfach
beef,steak | Rindersteak, gegrillt | 180 | 2 | Rinderfiletsteak, gegrillt; Schweinekotelett, gebraten; Nackensteak, mariniert, gegrillt; Rinderbraten mit Soße
beer | Bier, Pils | 330 | 2 | Weizenbier; Bier, alkoholfrei; Radler; Apfelschorle
beet | Rote Bete, gekocht | 120 | 2
bell_pepper,pepper_veggie | Paprika, rot | 100 | 2 | Paprika, gelb; Paprika, grün; Gefüllte Paprika mit Hackfleisch
berry | Beerenmischung | 125 | 1 | Johannisbeeren, rot; Himbeeren; Heidelbeeren
birthday_cake,wedding_cake | Erdbeer-Sahne-Torte | 120 | 2 | Schokoladentorte; Schwarzwälder Kirschtorte; Käsesahnetorte
biryani | Curryreis | 300 | 2 | Nasi Goreng; Paella; Reis, gekocht; Gemüserisotto
biscotti,biscuit | Butterkeks | 25 | 2 | Butterkeks mit Schokolade; Doppelkeks mit Kakaocreme; Spritzgebäck
blackberry | Brombeeren | 125 | 2
blueberry | Heidelbeeren | 125 | 2
bread | Mischbrot | 60 | 2 | Vollkornbrot; Weißbrot; Brötchen; Vollkornbrötchen; Toastbrot; Baguette
broccoli | Brokkoli, gekocht | 150 | 2 | Brokkoli, roh; Brokkoliauflauf
brownie | Brownie | 60 | 2 | Schokoladenkuchen
bruschetta | Baguette | 60 | 2 | Baguettebrötchen Tomate-Mozzarella
burrito | Burrito mit Rindfleisch | 250 | 2 | Wrap mit Hähnchen; Döner Kebab, Kalb/Rind; Döner, vegetarisch
butter | Butter | 10 | 2 | Margarine; Kräuterbutter
cake,cake_regular | Rührkuchen | 90 | 2 | Schokoladenkuchen; Käsekuchen; Apfelkuchen; Marmorkuchen; Streuselkuchen; Erdbeerkuchen; Zitronenkuchen
candy,candy_cane,candy_other,lollipop | Fruchtgummi | 25 | 2 | Bonbon; Lakritz; Schokolinsen; Marshmallows
cantaloupe,melon,honeydew | Honigmelone | 150 | 2 | Wassermelone
caprese | Tomate-Mozzarella | 200 | 2 | Tomatensalat
caramel,taffy | Weichkaramellen | 20 | 2
carrot | Karotte | 80 | 2 | Karotten, gekocht; Karottensalat
cashew | Cashewkerne | 25 | 2 | Cashewkerne, geröstet und gesalzen
casserole | Nudelauflauf mit Schinken | 350 | 2 | Lasagne Bolognese; Kartoffelgratin; Brokkoliauflauf; Moussaka
cauliflower | Blumenkohl, gekocht | 150 | 2 | Blumenkohl, roh
celery | Staudensellerie | 60 | 2
cephalopod | Tintenfischringe, frittiert | 150 | 2
cereal | Müsli mit Milch und Obst | 250 | 2 | Cornflakes; Knuspermüsli; Haferflocken mit Milch und Obst; Schokomüsli
cheese | Gouda | 30 | 2 | Emmentaler; Mozzarella; Feta; Camembert; Bergkäse; Frischkäse, natur; Scheibenkäse
cheesecake | Käsekuchen | 120 | 2 | Käsesahnetorte
cherry | Kirschen, süß | 125 | 2
chestnut | Maronen, gebacken | 60 | 2
chocolate | Vollmilchschokolade | 25 | 2 | Zartbitterschokolade; Schokoriegel mit Karamell und Keks; Weiße Schokolade; Nussschokolade; Pralinen
chocolate_chip,cookie | Cookie mit Schokostückchen | 30 | 2 | Butterkeks; Haferflockenplätzchen; Müslikeks
citrus_fruit | Orange | 150 | 1 | Mandarine; Zitrone; Grapefruit
clam,mussel,oyster | Miesmuscheln | 100 | 2
cocktail | Cocktail, Caipirinha | 250 | 2 | Cocktail, Mojito; Cocktail, Pina Colada
coconut | Kokosraspel | 20 | 2
coffee | Kaffee, schwarz | 200 | 2 | Cappuccino; Milchkaffee; Latte macchiato; Kaffee mit Milch; Espresso; Kakao mit Vollmilch
coleslaw | Krautsalat | 120 | 2 | Coleslaw
corn | Maiskolben, gekocht | 120 | 2 | Mais, Dose
crab,lobster,shellfish_prepared | Garnelen | 100 | 2 | Miesmuscheln; Tintenfischringe, frittiert
cranberry | Cranberries, getrocknet | 25 | 2
crepe,pancake | Pfannkuchen | 150 | 2 | Quarkpfannkuchen; Kaiserschmarrn; Waffel
croissant | Croissant | 60 | 2 | Schokocroissant
cucumber | Gurke | 80 | 2 | Gurkensalat mit Essigdressing; Gewürzgurke
cupcake,muffin | Schokomuffin | 80 | 2 | Heidelbeermuffin
curry | Hähnchen in Currysoße | 300 | 2 | Hähnchenschenkel in Currysoße; Currysoße, indisch
daikon | Rettich | 60 | 2
dessert | Schokoladenpudding | 150 | 1 | Vanillepudding; Tiramisu; Mousse au chocolat; Rote Grütze; Panna cotta; Speisequark 20 %; Naturjoghurt 3,5 %
donut | Donut | 60 | 2 | Donut mit Schokoglasur; Berliner mit Konfitüre
dumpling,gyoza,pierogi,wonton | Maultaschen, gegart | 250 | 2 | Ravioli mit Fleisch, gekocht; Tortellini mit Fleisch, gekocht; Kartoffelklöße, halb und halb; Lasagne Bolognese
edamame | Edamame | 100 | 2
egg | Ei, gekocht | 55 | 2 | Spiegelei; Rührei; Omelett
eggplant | Aubergine | 150 | 2 | Moussaka; Ratatouille
falafel | Falafel, frittiert | 120 | 2 | Falafel im Fladenbrot
fig | Feige | 50 | 2 | Feige, getrocknet
fish | Lachs, gebraten | 150 | 1 | Seelachsfilet, paniert; Forelle gebraten ohne Fett (Pfanne); Fischstäbchen, gebraten
flan,pudding | Vanillepudding | 150 | 2 | Schokoladenpudding; Panna cotta; Grießpudding; Milchreis
fondue | Käsefondue (mit Alkohol) | 250 | 2
fried_chicken | Schweineschnitzel, paniert | 180 | 2 | Hähnchenschnitzel, paniert; Wiener Schnitzel; Cordon bleu vom Schwein; Hähnchenflügel, gegrillt; Falafel, frittiert; Veganes Schnitzel
fried_egg | Spiegelei | 60 | 2 | Spiegelei, ohne Fett; Bauernfrühstück
fries | Pommes frites | 150 | 2 | Pommes frites, Backofen; Pommes mit Mayonnaise; Pommes mit Ketchup; Bratkartoffeln; Kroketten; Süßkartoffelpommes; Kartoffelchips
frozen_dessert,ice_cream | Vanilleeis | 100 | 2 | Schokoladeneis; Fruchteis; Erdbeereis, Sahne; Eis in der Waffel, Vanille; Kartoffelpüree
fruit | Obstsalat | 150 | 1
fruitcake | Christstollen | 60 | 2
gingerbread | Lebkuchen mit Schokolade | 40 | 2 | Spekulatius
grape | Weintrauben | 100 | 2
grapefruit | Grapefruit | 150 | 2
green_beans | Grüne Bohnen, gekocht | 150 | 2
grilled_chicken,satay | Hähnchenbrust, gegrillt | 150 | 2 | Hähnchenschenkel aus dem Ofen; Brathähnchen; Schaschlik, gegrillt
guacamole | Guacamole | 60 | 2
guava | Guave roh | 100 | 2
habanero,jalapeno | Peperoni, rot | 15 | 2
ham | Kochschinken | 40 | 2 | Parmaschinken; Schwarzwälder Schinken; Lachsschinken
hamburger | Hamburger | 200 | 2 | Cheeseburger; Chickenburger
honey | Honig | 20 | 2
hotdog | Hot Dog | 130 | 2 | Bratwurst im Brötchen; Bockwurst mit Brötchen
hummus | Hummus | 60 | 2
jello | Zitronenwackelpudding | 150 | 2 | Rote Grütze
jelly | Konfitüre | 20 | 2 | Fruchtaufstrich
juice | Orangensaft | 200 | 2 | Apfelsaft; Multivitaminsaft, 100 %; Apfelschorle; Traubensaft
kebab,shawarma | Döner Kebab, Kalb/Rind | 350 | 2 | Döner Kebab, Hähnchen; Döner, vegetarisch; Schaschlik, gegrillt; Gyros vom Schwein; Lahmacun mit Salat
kiwi | Kiwi | 75 | 2
kohlrabi | Kohlrabi, gekocht | 150 | 2 | Kohlrabi, roh
leek | Lauch, gekocht | 150 | 2
lemon | Zitrone | 20 | 0
lettuce | Kopfsalat mit Essig-Öl-Dressing | 80 | 2 | Kopfsalat; Feldsalat mit Essig-Öl-Dressing; Eisbergsalat
lime | Limette | 20 | 0
lychee | Litschi | 60 | 2
macadamia | Macadamianuss | 25 | 2
mackerel | Räuchermakrele | 100 | 2 | Makrele gegrillt
mandarine | Mandarine | 80 | 2 | Clementine; Orange
mango | Mango | 150 | 2
margarita | Cocktail, Margarita | 150 | 2
marshmallow | Marshmallows | 20 | 2
meat | Rindersteak, gegrillt | 180 | 1 | Schweineschnitzel, natur gebraten; Schweinekotelett, gebraten; Hähnchenbrust, gegrillt; Frikadellen, gebraten; Rindergulasch, ungarisch; Schweinebraten mit brauner Soße
meatball | Frikadellen, gebraten | 120 | 2 | Königsberger Klopse; Falafel, frittiert
milkshake | Milchshake 3,5 % Fett, aromatisiert, gesüßt | 300 | 2 | Kakao mit Vollmilch; Eiskaffee
mojito | Cocktail, Mojito | 250 | 2
mushroom | Champignons, gebraten | 80 | 2 | Champignons, roh; Pfifferlinge
mustard | Senf, mittelscharf | 10 | 2 | Senf, süß
naan,pita | Fladenbrot | 90 | 2 | Tortilla-Wrap
nachos | Tortillachips | 60 | 2
nectarine | Nektarine | 130 | 2 | Pfirsich
nut | Studentenfutter | 30 | 2 | Walnüsse; Haselnüsse; Mandeln; Erdnüsse, geröstet; Cashewkerne
oatmeal | Porridge mit Milch | 300 | 2 | Porridge mit Wasser; Müsli mit Joghurt und Obst; Bircher Müsli; Milchreis
omelet | Omelett | 150 | 2 | Rührei; Pfannkuchen; Bauernfrühstück
onion | Zwiebel | 40 | 2
oranges | Orange | 150 | 2 | Mandarine
paella | Paella | 350 | 2 | Nasi Goreng
papaya | Papaya | 150 | 2
passionfruit | Maracuja/Passionsfrucht, roh | 40 | 2
pasta | Nudeln mit Tomatensoße | 350 | 2 | Nudeln mit Bolognese; Nudeln Carbonara; Nudeln mit Pesto; Nudeln mit Gorgonzolasoße; Nudeln mit Thunfisch; Nudelpfanne mit Gemüse und Ei; Käsespätzle; Nudeln, gekocht
spaghetti | Nudeln mit Bolognese | 350 | 2 | Nudeln mit Tomatensoße; Nudeln Carbonara; Spaghetti aglio e olio; Nudeln mit Pesto; Nudeln mit Gorgonzolasoße; Nudeln, gekocht
pastry | Quarkplunder | 80 | 2 | Zimtschnecke; Nussschnecke; Apfeltasche; Franzbrötchen; Schweineohr
pea | Erbsen, grün, gekocht | 100 | 2 | Erbsen-Möhren-Gemüse
peach | Pfirsich | 125 | 2 | Nektarine
peanut | Erdnüsse, geröstet | 25 | 2 | Erdnüsse, gesalzen
pear | Birne | 160 | 2
pecan | Pekannuss | 25 | 2 | Walnüsse
pepperoni,salami | Salami | 25 | 2 | Geflügelsalami; Cabanossi
persimmon | Kaki | 150 | 2
pickle | Gewürzgurke | 40 | 2
pie | Apfelkuchen, gedeckt | 130 | 2 | Apfelkuchen; Quiche Lorraine; Käsekuchen; Zwetschgenkuchen
pineapple | Ananas | 125 | 2
pistachio | Pistazien | 25 | 2
pizza | Pizza Margherita | 350 | 2 | Pizza Salami; Pizza Funghi; Pizza Prosciutto; Pizza Hawaii; Pizza Tonno; Pizza Quattro Formaggi; Flammkuchen, Elsässer Art; Lasagne Bolognese
plum | Pflaumen | 80 | 2 | Zwetschgen
pomegranate | Granatapfel | 80 | 2
popcorn | Popcorn, süß | 30 | 2
popsicle | Eis am Stiel mit Schokoüberzug | 80 | 2 | Fruchteis
potato | Kartoffeln, gekocht | 200 | 2 | Bratkartoffeln; Kartoffelpüree; Ofenkartoffel mit Kräuterquark; Kartoffelsalat mit Brühe; Kartoffelsalat mit Mayonnaise; Pommes frites; Kroketten
poultry,rotisserie | Brathähnchen | 200 | 2 | Hähnchenschenkel aus dem Ofen; Hähnchenbrust, gegrillt; Hähnchenflügel, gegrillt
pretzel | Laugenbrezel | 85 | 2 | Butterbrezel
pumpkin | Hokkaido-Kürbis, gekocht | 150 | 2 | Kürbiscremesuppe
quesadilla,taco | Burrito mit Rindfleisch | 180 | 2 | Wrap mit Hähnchen; Döner Kebab, Kalb/Rind; Lahmacun mit Salat
quinoa | Quinoa, gekocht | 180 | 2 | Couscous, gekocht; Bulgur, gekocht
radish | Radieschen | 50 | 2
ramen | Nudelsuppe | 400 | 2 | Hühnernudelsuppe; Misosuppe; Chinesische Suppe, scharf
raspberry | Himbeeren | 125 | 2
red_wine,wine,sangria | Rotwein, trocken | 150 | 2 | Weißwein, trocken; Weinschorle; Traubensaft
rhubarb | Rhabarber | 150 | 2
rice | Reis, gekocht | 180 | 2 | Naturreis, gekocht; Nasi Goreng; Curryreis; Gemüserisotto; Milchreis
risotto | Risotto mit Parmesan | 300 | 2 | Gemüserisotto; Reis, gekocht; Milchreis
salad | Gemischter Salat mit Essig-Öl-Dressing | 150 | 2 | Gemischter Salat mit Joghurtdressing; Griechischer Salat; Tomatensalat; Gurkensalat mit Essigdressing; Nudelsalat mit Mayonnaise; Kartoffelsalat mit Brühe
salmon | Lachs, gebraten | 150 | 2 | Räucherlachs; Lachs, roh
samosa,springroll | Frühlingsrollen, vegetarisch | 120 | 2 | Frühlingsrollen mit Schweinefleisch; Börek mit Spinat und Schafskäse
sandwich | Baguettebrötchen Schinken-Käse | 150 | 2 | Clubsandwich mit Hähnchen; Baguettebrötchen Tomate-Mozzarella; Schinken-Käse-Toast, überbacken; Döner Kebab, Kalb/Rind; Bratwurst im Brötchen; Backfisch-Brötchen
sardine,anchovy | Ölsardinen | 60 | 2
sauerkraut | Sauerkraut, gekocht | 150 | 2
sausage | Bratwurst | 120 | 2 | Wiener Würstchen; Currywurst mit Ketchup; Bockwurst; Rostbratwürstchen; Weißwurst; Vegetarische Bratwurst
scallop | Pilgermuschel/Jakobsmuschel, gebraten ohne Fett (Pfanne) | 100 | 2
scone | Milchbrötchen | 60 | 2
scrambled_eggs | Rührei | 120 | 2 | Omelett; Bauernfrühstück
seafood,shellfish | Garnelen | 120 | 1 | Lachs, gebraten; Miesmuscheln; Tintenfischringe, frittiert
smoothie | Smoothie, rot | 250 | 2 | Smoothie, gelb
soda | Cola | 330 | 2 | Cola ohne Zucker; Orangenlimonade; Zitronenlimonade; Cola-Mix; Apfelschorle
souffle | Käsesoufflee | 150 | 2
soup | Gemüsesuppe | 300 | 2 | Tomatensuppe; Rindergulasch, ungarisch; Kartoffelsuppe; Linseneintopf; Kürbiscremesuppe; Hühnersuppe; Gulaschsuppe; Nudelsuppe
souvlaki | Schaschlik, gegrillt | 200 | 2 | Gyros vom Schwein; Hähnchenbrust, gegrillt
spareribs | Schweinerippchen gekocht | 250 | 2 | Schweinekotelett, gebraten; Rindersteak, gegrillt
sparkling_wine | Sekt, trocken | 100 | 2
spinach | Spinat, gekocht | 150 | 2 | Spinat, roh
starfruit | Karambole/Sternfrucht, roh | 90 | 2
stir_fry | Gemüsepfanne | 250 | 2 | Nudelpfanne mit Gemüse und Ei; Ratatouille; Asiatische Gemüsemischung
strawberry | Erdbeeren | 150 | 2
strudel | Apfelstrudel | 150 | 2
sunflower_seeds | Sonnenblumenkerne | 15 | 2
sushi | Sushi mit Lachs | 200 | 2 | Sushi, vegan
tabbouleh | Couscouspfanne mit Gemüse | 200 | 2 | Couscous, gekocht
tea_drink | Kräutertee | 200 | 2 | Schwarzer Tee; Grüner Tee; Früchtetee; Pfefferminztee; Eistee
tempura | Seelachsfilet, paniert | 150 | 2 | Fischstäbchen, gebraten; Tintenfischringe, frittiert; Garnelen; Kartoffelchips
tiramisu | Tiramisu | 120 | 2
tomato | Tomate | 80 | 2 | Tomatensalat; Tomate-Mozzarella
tortilla | Tortilla-Wrap | 60 | 2 | Wrap mit Hähnchen
trout | Forelle gebraten ohne Fett (Pfanne) | 150 | 2 | Räucherforelle
tuna | Thunfisch, Dose im eigenen Saft | 100 | 2 | Thunfisch, Dose in Öl; Thunfisch, roh; Thunfischsalat mit Mayonnaise
vegetable | Gemüsepfanne | 200 | 1 | Ratatouille; Kaisergemüse; Asiatische Gemüsemischung
waffle | Waffel | 80 | 2
water | Mineralwasser | 250 | 2 | Leitungswasser; Zitronenlimonade
watermelon | Wassermelone | 200 | 2
white_bread | Weißbrot | 60 | 2 | Baguette; Brötchen; Toastbrot; Mischbrot
white_wine | Weißwein, trocken | 150 | 2 | Weinschorle; Sekt, trocken; Apfelsaft
yogurt | Naturjoghurt 3,5 % | 150 | 2 | Fruchtjoghurt 3,5 %; Naturjoghurt 1,5 %; Skyr, natur; Magerquark; Müsli mit Joghurt und Obst
zucchini | Zucchini | 150 | 2
"""

# Oberbegriff: Unterbegriffe, so wie Vision sie verschachtelt.
BROADER = {
    "fruit": "apple apricot avocado banana berry cherry citrus_fruit coconut fig grape guava kiwi lychee mango melon nectarine papaya passionfruit peach pear persimmon pineapple plum pomegranate rhubarb starfruit",
    "berry": "blackberry blueberry cranberry raspberry strawberry",
    "melon": "cantaloupe honeydew watermelon",
    "citrus_fruit": "grapefruit lemon lime mandarine oranges",
    "vegetable": "artichoke arugula asparagus bean beet broccoli carrot cauliflower celery corn cucumber daikon eggplant kohlrabi leek lettuce mushroom onion pepper_veggie potato pumpkin radish spinach stir_fry tomato zucchini",
    "bean": "edamame green_beans pea",
    "pepper_veggie": "bell_pepper habanero jalapeno",
    "bread": "bagel bruschetta croissant naan pita pretzel tortilla white_bread",
    "dessert": "baklava brownie cake cookie flan frozen_dessert jello pie pudding tiramisu",
    "cake": "birthday_cake cake_regular cheesecake cupcake fruitcake muffin pancake waffle wedding_cake",
    "frozen_dessert": "ice_cream popsicle",
    "candy": "candy_cane candy_other caramel chocolate lollipop marshmallow taffy",
    "cookie": "biscotti biscuit chocolate_chip gingerbread",
    "meat": "bacon beef ham hamburger hotdog meatball pepperoni poultry salami sausage spareribs steak",
    "poultry": "fried_chicken grilled_chicken rotisserie",
    "seafood": "cephalopod fish salmon shellfish",
    "fish": "anchovy mackerel sardine trout tuna",
    "shellfish": "clam crab lobster mussel oyster scallop shellfish_prepared",
    "nut": "almond cashew chestnut macadamia peanut pecan pistachio",
    "rice": "biryani paella risotto",
    "egg": "fried_egg omelet scrambled_eggs",
    "wine": "red_wine sangria sparkling_wine white_wine",
    "dumpling": "gyoza pierogi samosa wonton",
}

# Mehrere Unterbegriffe zugleich sprechen für die Mischung.
MIXTURES = ["berry", "nut"]

# Gericht: Zutaten, die darin zu sehen sind und nicht extra zählen.
PARTS = {
    "hamburger": "bacon bagel bread cheese cucumber egg ham lettuce mushroom mustard onion pickle salad sandwich tomato white_bread",
    "hotdog": "bread cheese lettuce mustard onion pickle sandwich sausage white_bread",
    "sandwich": "arugula bacon bagel bread cheese cucumber egg ham lettuce mustard onion pickle salad salami tomato white_bread",
    "pizza": "arugula bacon bread casserole cheese ham mushroom naan onion pepperoni pineapple pita salami tomato",
    "caprese": "arugula cheese lettuce salad tomato",
    "salad": "arugula bell_pepper carrot celery cucumber lettuce onion pepper_veggie radish tomato",
    "coleslaw": "carrot salad",
    "sushi": "avocado cucumber egg fish rice salmon seafood shellfish shellfish_prepared tuna",
    "burrito": "bean cheese lettuce meat onion rice salad sandwich tomato tortilla",
    "taco": "bean cheese lettuce meat onion salad tomato tortilla",
    "quesadilla": "cheese tomato tortilla",
    "kebab": "bread lettuce meat onion pita salad sandwich tomato tortilla",
    "shawarma": "bread lettuce meat onion pita salad sandwich tomato tortilla",
    "soup": "carrot celery leek onion",
    "ramen": "egg onion pasta soup spaghetti spinach",
    "curry": "bell_pepper onion pepper_veggie soup",
    "stir_fry": "bell_pepper broccoli carrot celery green_beans mushroom onion pea pepper_veggie zucchini",
    "paella": "bell_pepper clam lemon mussel pea pepper_veggie shellfish shellfish_prepared",
    "pasta": "cheese onion tomato",
    "spaghetti": "cheese onion tomato",
    "omelet": "cheese onion tomato",
    "casserole": "cheese tomato",
    "nachos": "cheese jalapeno",
    "guacamole": "avocado onion tomato",
    "bruschetta": "tomato",
    "cake": "blueberry cherry chocolate chocolate_chip cookie raspberry strawberry",
    "cheesecake": "blueberry cherry raspberry strawberry",
    "cupcake": "chocolate chocolate_chip",
    "muffin": "blueberry chocolate chocolate_chip",
    "brownie": "chocolate chocolate_chip",
    "cookie": "chocolate",
    "pie": "apple blueberry cherry",
    "ice_cream": "biscuit chocolate waffle",
    "smoothie": "berry blueberry raspberry strawberry",
    "juice": "apple citrus_fruit oranges",
    "tiramisu": "chocolate coffee",
    "coffee": "biscuit chocolate cookie",
    "tea_drink": "lemon",
}

# Sehen sich auf Fotos zum Verwechseln ähnlich: Nur der sicherste Begriff bleibt.
ALIKE = [
    "coffee tea_drink", "beer juice tea_drink", "fries potato", "pasta spaghetti", "apple apricot mango nectarine peach persimmon plum pomegranate",
    "omelet pancake scrambled_eggs", "beef spareribs steak", "falafel meatball", "burrito samosa springroll", "pudding soup yogurt", "bean chocolate_chip",
]

# Gericht | dazu erkannt | genaueres Lebensmittel | Menge
PAIRS = """
hamburger | cheese | Cheeseburger | 220
pizza | pepperoni salami | Pizza Salami | 350
pizza | ham | Pizza Prosciutto | 350
pizza | mushroom | Pizza Funghi | 350
pasta | beef meat meatball | Nudeln mit Bolognese | 350
salad | cheese | Griechischer Salat | 250
cake | chocolate | Schokoladenkuchen | 90
cake | strawberry | Erdbeerkuchen | 150
"""


def rows(text):
    return [[x.strip() for x in line.split("|")] for line in text.strip().splitlines()]


def main():
    db = sqlite3.connect(os.path.join(H, "..", "Data", "foods.sqlite"))
    codes = {}
    for name, code, rank in db.execute("SELECT name, code, rank FROM food ORDER BY rank"):
        codes[name] = code
    vision = set(open(os.path.join(H, "data", "vision_begriffe.txt")).read().split())
    problems = []

    def code(name):
        if name not in codes:
            problems.append(f"Lebensmittel fehlt: {name}")
        return codes.get(name, "")

    labels = {}
    for terms, name, grams, detail, *others in rows(T):
        rule = {"code": code(name), "grams": float(grams), "detail": int(detail)}
        if others:
            rule["others"] = [code(o.strip()) for o in others[0].split(";")]
        for term in terms.split(","):
            if term in labels:
                problems.append(f"Doppelt: {term}")
            labels[term] = rule
    broader = {child: parent for parent, children in BROADER.items() for child in children.split()}
    parts = {dish: sorted(items.split()) for dish, items in PARTS.items()}
    pairs = [{"dish": dish, "with": extra.split(), "rule": {"code": code(name), "grams": float(grams), "detail": 2, "others": labels[dish].get("others", [])}} for dish, extra, name, grams in rows(PAIRS)]
    used = set(labels) | set(broader) | set(broader.values()) | set(parts) | {p for items in parts.values() for p in items} | {t for group in ALIKE for t in group.split()} | {t for p in pairs for t in p["with"]}
    problems += [f"Kein Begriff von Vision: {t}" for t in sorted(used - vision)] + [f"Ohne Lebensmittel: {t}" for t in sorted(used - set(labels))]
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    table = {"labels": labels, "broader": broader, "mixtures": MIXTURES, "parts": parts, "alike": [group.split() for group in ALIKE], "pairs": pairs}
    target = os.path.join(H, "..", "Packages", "TonusCore", "Sources", "TonusCore", "Resources", "photo_labels.json")
    json.dump(table, open(target, "w"), ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    print(len(labels), "Begriffe,", len(set(r["code"] for r in labels.values())), "Lebensmittel,", os.path.getsize(target) // 1024, "KB")


if __name__ == "__main__":
    main()
