"""Itens de mobília: textos, preços e ícones. Chamado por build_furniture.py."""
from PIL import Image

CITY = {"bastiao": ("Bastião", 1.0), "altarrubra": ("Altarrubra", 1.3), "porto_bruma": ("Porto da Bruma", 1.5),
        "solmorto": ("Solmorto", 2.0), "fortefrio": ("Fortefrio", 2.5)}
# Nome e descrição na ordem Bastião, Altarrubra, Porto da Bruma, Solmorto, Fortefrio.
TEXTS = {
    "bed": [
        ("Cama da Copa", "Cabeceira de carvalho com folhas entalhadas. Dá para dormir nela, na sua casa."),
        ("Cama do Trigal", "Pinho claro e uma colcha de retalhos que levou um inverno. Dá para dormir nela, na sua casa."),
        ("Beliche do Capitão", "Feita como um casco, com cabo na amurada. Só falta balançar. Dá para dormir nela, na sua casa."),
        ("Leito das Areias", "Cedro baixo, três almofadas e uma manta bordada a ouro. Dá para dormir nele, na sua casa."),
        ("Cama do Caçador", "Troncos inteiros e uma pele que ninguém quer largar de manhã. Dá para dormir nela, na sua casa."),
    ],
    "bed_double": [
        ("Cama de Casal da Copa", "Larga o bastante para dois e para o cachorro. Dá para dormir nela, na sua casa."),
        ("Cama de Casal do Trigal", "Presente de casamento comum em Altarrubra. Dá para dormir nela, na sua casa."),
        ("Cama do Almirante", "Popa alta, proa baixa e uma âncora no meio da manta. Dá para dormir nela, na sua casa."),
        ("Leito do Oásis", "Seis almofadas. Ninguém soube dizer para que servem as outras quatro. Dá para dormir nele, na sua casa."),
        ("Cama do Jarl", "Precisa de quatro pessoas para montar e de um urso a menos na serra. Dá para dormir nela, na sua casa."),
    ],
    "wardrobe": [
        ("Armário de Carvalho", "Portas com folhas da Copa Viva. Guarda 20 tipos de item."),
        ("Armário de Fazenda", "Portas pintadas à mão e um cesto em cima. Guarda 20 tipos de item."),
        ("Armário de Bordo", "Escotilhas de vidro grosso, para ver sem abrir. Guarda 20 tipos de item."),
        ("Armário de Treliça", "A treliça de cedro deixa o ar passar e a poeira também. Guarda 20 tipos de item."),
        ("Armário de Tronco", "Dobradiças de ferro que rangem no frio. Guarda 20 tipos de item."),
    ],
    "chest": [
        ("Baú Entalhado", "Cantoneiras de latão e fecho firme. Guarda 12 tipos de item."),
        ("Baú de Enxoval", "Pintado de vermelho, com tulipas na frente. Guarda 12 tipos de item."),
        ("Arca de Marujo", "Alças de corda e madeira que já viu sal. Guarda 12 tipos de item."),
        ("Cofre de Cedro", "O perfume do cedro afasta as traças e atrai curiosos. Guarda 12 tipos de item."),
        ("Arca Ferrada", "Cintas de ferro e uma pele para sentar em cima. Guarda 12 tipos de item."),
    ],
    "bookshelf": [
        ("Estante da Copa", "Livros de botânica e um vasinho que insiste em crescer."),
        ("Estante da Cozinha", "Receitas, potes de geleia e as contas da colheita."),
        ("Estante de Cartas Náuticas", "Diários de bordo e um navio dentro de uma garrafa."),
        ("Estante do Escriba", "Tratados de astronomia entre ânforas douradas."),
        ("Estante das Sagas", "Sagas encadernadas em couro, um crânio e cristais de gelo."),
    ],
    "table": [
        ("Mesa de Carvalho", "Uma passadeira verde, flores do dia e uma caneca."),
        ("Mesa Xadrez", "Toalha limpa e pão quente. O resto é conversa."),
        ("Mesa de Cartas", "O mapa vem junto. O tesouro, não."),
        ("Mesa de Chá", "Bandeja redonda de latão com bule e dois copos."),
        ("Mesa de Ferro e Tronco", "Aguenta canecas, cotovelos e discussões."),
    ],
    "table_long": [
        ("Mesa de Banquete", "Para receber gente. Ou espalhar a pilhagem da semana."),
        ("Mesa da Colheita", "Nela cabem a família, os vizinhos e quem estiver passando."),
        ("Mesa da Cabine", "Carta náutica, luneta e um prato que não escorrega."),
        ("Mesa dos Mercadores", "Tâmaras, chá e cedro com friso de turquesa."),
        ("Mesa do Salão", "Tábuas de um pinheiro só. O assado é decorativo."),
    ],
    "chair": [
        ("Cadeira Entalhada", "Encosto alto com uma folha no topo."),
        ("Cadeira de Palhinha", "Leve e trançada com palha do último trigo."),
        ("Cadeira do Convés", "Encosto de rede e assento listrado."),
        ("Poltrona de Almofadas", "Quem senta costuma perder o compromisso seguinte."),
        ("Cadeira de Pele", "Quente até nas noites de nevasca."),
    ],
    "stool": [
        ("Banqueta Verde", "Almofada costurada com a folha da cidade."),
        ("Banqueta de Palha", "Boa para ordenhar e para amarrar as botas."),
        ("Banqueta de Corda", "Uma barrica pequena com cabo enrolado em cima."),
        ("Pufe Dourado", "Gomos de couro turquesa com costura dourada."),
        ("Cepo com Pele", "Um pedaço de tronco que subiu na vida."),
    ],
    "bench": [
        ("Banco da Praça", "Carvalho com uma passadeira de folhas."),
        ("Banco da Varanda", "Duas almofadas xadrez e lugar para três."),
        ("Banco do Cais", "Tábuas alvejadas, presas com cabo de navio."),
        ("Divã Listrado", "Baixo, macio e com almofada nas duas pontas."),
        ("Banco de Peles", "Tronco partido ao meio sob uma pele de alce."),
    ],
    "weapon_rack": [
        ("Suporte de Armas da Guarda", "Dois ganchos sobre veludo verde. Expõe 2 armas."),
        ("Suporte de Armas da Milícia", "O pano vermelho disfarça as manchas. Expõe 2 armas."),
        ("Suporte de Arpões", "Rede, cabos e lugar para algo afiado. Expõe 2 armas."),
        ("Suporte de Cimitarras", "Arcos de cedro com friso dourado. Expõe 2 armas."),
        ("Suporte de Machados", "Galhada de alce em cima, aço embaixo. Expõe 2 armas."),
    ],
    "armor_stand": [
        ("Manequim do Escudeiro", "Fica parado melhor que qualquer recruta. Expõe elmo, armadura e escudo."),
        ("Manequim da Milícia", "Recheado de palha, como manda o costume. Expõe elmo, armadura e escudo."),
        ("Manequim de Corda", "Cabo enrolado num mastro curto. Expõe elmo, armadura e escudo."),
        ("Manequim do Emir", "Forro turquesa e base de latão. Expõe elmo, armadura e escudo."),
        ("Manequim de Chifres", "Assusta visitas mesmo sem armadura. Expõe elmo, armadura e escudo."),
    ],
    "showcase": [
        ("Pedestal da Copa", "Almofada verde sobre carvalho. Expõe 1 item."),
        ("Pedestal da Feira", "Onde ficava o maior pão do ano. Expõe 1 item."),
        ("Cabrestante de Exposição", "Já içou âncoras. Hoje sustenta orgulho. Expõe 1 item."),
        ("Pedestal de Azulejos", "Azulejos turquesa e veludo carmim. Expõe 1 item."),
        ("Pedestal de Gelo", "Os cristais dos cantos não derretem. Expõe 1 item."),
    ],
    "fireplace": [
        ("Lareira de Pedra e Hera", "A hera nunca queima. Ninguém pergunta por quê. Ilumina a casa."),
        ("Lareira de Tijolos", "Cheira a lenha seca e a torta. Ilumina a casa."),
        ("Lareira do Farol", "Pedra do cais, garrafa no consolo e fogo firme. Ilumina a casa."),
        ("Lareira de Azulejos", "Adobe claro para as noites frias do deserto. Ilumina a casa."),
        ("Lareira da Nevasca", "Grade de ferro e galhada. A neve do consolo é teimosa. Ilumina a casa."),
    ],
    "lamp": [
        ("Luminária de Galho", "A trepadeira segura a lanterna por conta própria. Ilumina a casa."),
        ("Candelabro de Três Velas", "Três velas, um laço vermelho e pouca cera no chão. Ilumina a casa."),
        ("Lanterna de Navio", "Latão polido e vidro à prova de vento. Ilumina a casa."),
        ("Lanterna Vazada", "O metal furado desenha estrelas na parede. Ilumina a casa."),
        ("Braseiro de Gelo", "Uma chama azul que aquece quase nada. Ilumina a casa."),
    ],
    "plant": [
        ("Samambaia", "Precisa de água, sombra e elogios."),
        ("Vaso de Girassóis", "Viram para a janela durante a manhã."),
        ("Hortênsias Azuis", "O ar salgado fez bem a elas."),
        ("Palmeira de Vaso", "Dá sombra para um gato pequeno."),
        ("Pinheiro Anão", "A neve dele cai quando alguém bate a porta."),
    ],
    "rug": [
        ("Tapete da Copa Viva", "A árvore da corte, bordada em lã verde."),
        ("Tapete do Sol", "Um sol de oito pontas entre espigas."),
        ("Tapete da Rosa dos Ventos", "Lã azul e borda de cabo trançado. Aponta para o norte."),
        ("Tapete de Losangos", "Mil e um nós por palmo, segundo quem vendeu."),
        ("Pele de Urso Branco", "O urso era maior nas histórias."),
    ],
    "barrel": [
        ("Barril de Cerveja", "Marcado com a folha. Está vazio, infelizmente."),
        ("Barril de Trigo", "Grãos dourados até a borda."),
        ("Barril de Peixe", "Sardinhas em sal. O cheiro é de brinde."),
        ("Barril de Açafrão", "Vale mais pelo que tem dentro."),
        ("Barril de Neve", "Serve para conservar carne e fazer bola de neve."),
    ],
    "crate": [
        ("Caixote de Ervas", "Folhas e frutinhas da floresta."),
        ("Caixote de Frutas", "Maçãs e peras da última colheita."),
        ("Caixote de Cordame", "Cabo enrolado do jeito certo."),
        ("Caixote de Tecidos", "Três rolos de seda, nenhum da mesma cor."),
        ("Caixote de Peles", "Peles curtidas, prontas para virar cobertor."),
    ],
}


def price(base, factor):
    value = base * factor
    step = 5 if value < 200 else 10 if value < 1000 else 50
    return int(value / step + .5) * step


def icon(big):
    """Reduz por área para 32 x 32 e refaz o contorno de 1 pixel."""
    big = big.crop(big.getbbox())
    scale = min(1.0, 30 / max(big.size))
    w, h = max(1, round(big.width * scale)), max(1, round(big.height * scale))
    small = big.convert("RGBa").resize((w, h), Image.BOX).convert("RGBA")
    im = Image.new("RGBA", (32, 32))
    x0, y0 = (32 - w) // 2, (32 - h) // 2
    solid = set()
    for x in range(w):
        for y in range(h):
            r, g, b, a = small.getpixel((x, y))
            if a >= 120:
                # A média apaga um pouco a cor. Este ajuste devolve o contraste.
                m = (r + g + b) / 3
                c = [max(0, min(255, round((v - m) * 1.18 + (m - 110) * 1.16 + 114))) for v in (r, g, b)]
                im.putpixel((x0 + x, y0 + y), (*c, 255))
                solid.add((x0 + x, y0 + y))
    for x, y in solid:
        for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if q not in solid and 0 <= q[0] < 32 and 0 <= q[1] < 32:
                im.putpixel(q, (38, 22, 30, 255))
    return im


def write_items(root, catalog, styles, draw, write_json):
    items = {}
    for kind, row in catalog.items():
        if not row[2]:
            continue
        for i, style in enumerate(styles):
            name, text = TEXTS[kind][i]
            item_id = f"furn_{kind}_{style}"
            items[item_id] = {"name": name, "description": text, "type": "furniture", "kind": kind, "style": style,
                              "stack": True, "rarity": "common", "value": price(row[6], CITY[style][1])}
            icon(draw(kind, style)).save(root / "assets/sprites/items" / f"{item_id}.png")
    path = root / "data/items/furniture.json"
    write_json(path, items)
    print(f"{len(items)} itens em {path.name}")
