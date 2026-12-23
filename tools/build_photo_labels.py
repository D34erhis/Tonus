#!/usr/bin/env python3
"""Ordnet Bildbegriffe der Vision-Bibliothek (VNClassifyImageRequest) Lebensmitteln zu.
Zeile: Begriffe | Name in foods.sqlite | typische Menge in g | 2 = konkret, 1 = Sammelbegriff"""
import json, os, sqlite3, sys
H = os.path.dirname(os.path.abspath(__file__))
T = """
apple | Apfel | 150 | 2
apricot | Aprikose | 50 | 2
artichoke | Artischocke, gekocht | 120 | 2
arugula,rocket | Rucola | 30 | 2
asparagus | Spargel, gekocht | 200 | 2
avocado | Avocado | 80 | 2
bacon | Frühstücksspeck | 30 | 2
bagel | Brötchen | 90 | 2
baklava | Baklava | 50 | 2
banana | Banane | 120 | 2
bean,beans | Kidneybohnen, Dose | 150 | 2
beef,steak,filet_mignon,prime_rib | Rindersteak, gegrillt | 180 | 2
beer | Bier, Pils | 330 | 2
beet,beetroot | Rote Bete, gekocht | 120 | 2
bell_pepper,pepper_veggie | Paprika, rot | 120 | 2
berry | Beerenmischung | 125 | 1
birthday_cake,cake,cake_regular,layer_cake | Schokoladenkuchen | 90 | 2
biryani,fried_rice,paella,risotto,pilaf | Nasi Goreng | 350 | 2
biscotti,biscuit,cookie,chocolate_chip,gingerbread | Butterkeks | 25 | 2
blackberry | Brombeeren | 125 | 2
blueberry | Heidelbeeren | 125 | 2
bread,baguette,loaf,ciabatta | Mischbrot | 60 | 2
broccoli | Brokkoli, gekocht | 150 | 2
brownie | Brownie | 60 | 2
burrito,wrap,fajita,enchilada | Burrito mit Rindfleisch | 250 | 2
butter | Butter | 10 | 2
cabbage | Weißkohl | 150 | 2
candy,candy_other,lollipop,candy_cane,gumdrop | Fruchtgummi | 25 | 2
cantaloupe,melon,honeydew | Honigmelone | 150 | 2
caprese | Tomate-Mozzarella | 200 | 2
carrot | Karotte | 100 | 2
casserole,gratin | Nudelauflauf mit Schinken | 350 | 2
cauliflower | Blumenkohl, gekocht | 150 | 2
celery | Staudensellerie | 60 | 2
cereal,cornflakes | Cornflakes | 40 | 2
cheese,cheddar,gouda,brie | Gouda | 30 | 2
cheesecake | Käsekuchen | 120 | 2
cherry | Kirschen, süß | 125 | 2
chestnut | Maronen, gebacken | 60 | 2
chicken,fried_chicken,chicken_wing,rotisserie_chicken,poultry | Hähnchenbrust, gegrillt | 150 | 2
chili,chili_con_carne | Chili con carne mit Rinderhack | 350 | 2
chocolate,chocolate_bar,truffle | Vollmilchschokolade | 25 | 2
churros,doughnut,donut,fritter,beignet | Donut | 60 | 2
citrus_fruit,orange,tangerine,clementine,mandarin | Orange | 150 | 2
grapefruit | Grapefruit | 150 | 2
coconut | Kokosraspel | 40 | 2
coffee,espresso,latte | Kaffee, schwarz | 200 | 2
cappuccino | Cappuccino | 200 | 2
coleslaw | Krautsalat | 120 | 2
corn,corn_cob | Mais, Dose | 120 | 2
couscous | Couscous, gekocht | 180 | 2
crab,lobster,shrimp,prawn,shellfish,shellfish_prepared,scampi | Garnelen | 120 | 2
cracker | Cracker | 20 | 2
crepe,pancake,blini | Pfannkuchen | 150 | 2
croissant | Croissant | 60 | 2
cucumber | Gurke | 100 | 2
cupcake,muffin | Schokomuffin | 80 | 2
curry | Hähnchen in Currysoße | 350 | 2
custard,pudding,creme_brulee,flan,mousse | Schokoladenpudding | 150 | 2
dates,date_fruit | Datteln, getrocknet | 30 | 2
dessert,sweet | Schokoladenpudding | 150 | 1
dumpling,gyoza,wonton,pierogi,pelmeni,ravioli,tortellini | Maultaschen, gegart | 250 | 2
egg,boiled_egg,hard_boiled_egg | Ei, gekocht | 55 | 2
fried_egg,sunny_side_up | Spiegelei | 60 | 2
scrambled_eggs | Rührei | 120 | 2
omelet,omelette,frittata | Omelett | 150 | 2
eggplant,aubergine | Aubergine | 150 | 2
falafel | Falafel, frittiert | 120 | 2
fig | Feige | 50 | 2
fish,grilled_fish,fish_dish | Lachs, gebraten | 150 | 2
salmon | Lachs, gebraten | 150 | 2
fish_and_chips,fish_sticks | Fischstäbchen, gebraten | 150 | 2
french_fries,fries | Pommes frites | 150 | 2
french_toast | Arme Ritter | 150 | 2
fruit,fruit_salad | Obstsalat | 150 | 1
granola,muesli | Knuspermüsli | 50 | 2
grape,grapes | Weintrauben | 100 | 2
green_beans,string_bean | Grüne Bohnen, gekocht | 150 | 2
guacamole | Guacamole | 60 | 2
ham,prosciutto | Kochschinken | 40 | 2
hamburger,cheeseburger,burger | Hamburger | 200 | 2
hazelnut | Haselnüsse | 25 | 2
honey | Honig | 15 | 2
hotdog,hot_dog | Hot Dog | 130 | 2
hummus | Hummus | 60 | 2
ice_cream,frozen_dessert,gelato,sundae,sorbet,frozen_yogurt | Vanilleeis | 100 | 2
jam,marmalade,jelly | Konfitüre | 20 | 2
juice,orange_juice,smoothie | Orangensaft | 200 | 2
kebab,shawarma,gyro,doner | Döner Kebab, Kalb/Rind | 350 | 2
kiwi | Kiwi | 75 | 2
lasagna,lasagne,moussaka | Lasagne Bolognese | 350 | 2
leek | Lauch | 100 | 2
lemon | Zitrone | 50 | 2
lentil | Linsen, gekocht | 180 | 2
lettuce,salad,greens,greek_salad,caesar_salad | Gemischter Salat mit Essig-Öl-Dressing | 150 | 2
macaroni,mac_and_cheese | Käsespätzle | 300 | 2
pasta,spaghetti,noodles,penne,fettuccine,linguine | Nudeln mit Tomatensoße | 350 | 2
spaghetti_bolognese | Nudeln mit Bolognese | 350 | 2
carbonara | Nudeln Carbonara | 350 | 2
mango | Mango | 150 | 2
meatball,meatballs | Frikadellen, gebraten | 120 | 2
meat,grilled_meat,roast,pot_roast,barbecue_food | Rindersteak, gegrillt | 180 | 1
milk,milkshake | Vollmilch 3,5 % | 200 | 2
mushroom,mushrooms | Champignons, gebraten | 100 | 2
mussel,clam,oyster | Miesmuscheln | 100 | 2
nachos,tortilla_chips | Tortillachips | 50 | 2
chips,potato_chips,crisps | Kartoffelchips | 30 | 2
nut,nuts,almond,cashew,peanut,macadamia,pecan,pistachio | Studentenfutter | 30 | 2
walnut | Walnüsse | 25 | 2
oatmeal,porridge | Porridge mit Milch | 300 | 2
olive,olives | Oliven, schwarz | 25 | 2
onion | Zwiebel | 60 | 2
papaya | Papaya | 150 | 2
pastry,danish,eclair,strudel,turnover | Quarkplunder | 80 | 2
pea,peas | Erbsen, grün, gekocht | 100 | 2
peach,nectarine | Pfirsich | 125 | 2
pear | Birne | 160 | 2
pie,tart,quiche | Apfelkuchen | 120 | 2
pineapple | Ananas | 125 | 2
pita,naan,flatbread,tortilla | Fladenbrot | 90 | 2
pizza | Pizza Margherita | 350 | 2
plum | Pflaumen | 80 | 2
pomegranate | Granatapfel | 80 | 2
popcorn | Popcorn, süß | 30 | 2
pork,pork_chop,ribs,spareribs | Schweinekotelett, gebraten | 180 | 2
schnitzel | Schweineschnitzel, paniert | 180 | 2
potato,potatoes,baked_potato | Kartoffeln, gekocht | 200 | 2
mashed_potato,mashed_potatoes | Kartoffelpüree | 200 | 2
roasted_potatoes,hash_brown | Bratkartoffeln | 200 | 2
pretzel | Laugenbrezel | 85 | 2
pumpkin,squash | Hokkaido-Kürbis, gekocht | 150 | 2
radish | Radieschen | 50 | 2
raisin | Rosinen | 25 | 2
ramen,pho,noodle_soup | Hühner-Nudeleintopf | 400 | 2
raspberry | Himbeeren | 125 | 2
red_wine,wine,white_wine | Rotwein, trocken | 150 | 2
rice | Reis, gekocht | 180 | 2
salami,pepperoni | Salami | 25 | 2
sandwich,panini,sub,club_sandwich,blt | Clubsandwich mit Hähnchen | 180 | 2
sashimi,sushi,sushi_roll,maki | Sushi mit Lachs | 200 | 2
sauerkraut | Sauerkraut, gekocht | 150 | 2
sausage,bratwurst,wurst | Bratwurst | 120 | 2
currywurst | Currywurst mit Ketchup | 200 | 2
scone,roll,bun,bread_roll | Brötchen | 60 | 2
soda,cola,soft_drink | Cola | 330 | 2
soup,broth,bisque,gazpacho | Gemüsesuppe | 300 | 2
tomato_soup | Tomatensuppe | 300 | 2
stew,goulash | Rindergulasch, ungarisch | 300 | 2
spinach | Spinat, gekocht | 150 | 2
springroll,spring_roll,egg_roll,samosa | Frühlingsrollen, vegetarisch | 120 | 2
strawberry | Erdbeeren | 150 | 2
sweet_potato,yam | Süßkartoffel, gebacken | 200 | 2
taco,tacos,quesadilla | Burrito mit Rindfleisch | 180 | 2
tea,tea_drink,iced_tea | Kräutertee | 200 | 2
tiramisu | Tiramisu | 120 | 2
toast | Toastbrot | 50 | 2
tofu | Tofu | 120 | 2
tomato,cherry_tomato | Tomate | 100 | 2
vegetable,vegetables,stir_fry | Gemüsepfanne | 200 | 1
waffle | Waffel | 80 | 2
water,water_glass,mineral_water | Mineralwasser | 200 | 2
watermelon | Wassermelone | 200 | 2
yogurt,parfait | Naturjoghurt 3,5 % | 150 | 2
zucchini | Zucchini | 150 | 2
"""
db = sqlite3.connect(os.path.join(H, "..", "Tonus", "Resources", "Data", "foods.sqlite"))
names = {n.lower(): (c, n) for n, c in db.execute("SELECT name, code FROM food WHERE rank > 0")}
out, missing = {}, []
for line in T.strip().splitlines():
    labels, name, grams, detail = [x.strip() for x in line.split("|")]
    hit = names.get(name.lower())
    if not hit:
        cand = [n for k, (c, n) in names.items() if name.lower().split(",")[0] in k][:6]
        missing.append((name, cand)); continue
    for label in labels.split(","): out[label.strip()] = {"code": hit[0], "grams": float(grams), "detail": int(detail)}
json.dump(out, open(os.path.join(H, "..", "Packages", "TonusCore", "Sources", "TonusCore", "Resources", "photo_labels.json"), "w"), ensure_ascii=False, separators=(",", ":"), sort_keys=True)
print(len(out), "Begriffe,", len(missing), "ohne Treffer")
for m in missing: print("  ", m)
