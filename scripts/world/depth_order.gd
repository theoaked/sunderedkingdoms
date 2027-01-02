extends RefCounted
## Ordem de desenho do cenário (algoritmo do pintor).
##
## Um ponto com altura z aparece em (x, y - z): tudo cresce para cima, como se
## a câmera estivesse ao sul. Por isso, quem está mais ao norte é desenhado
## antes:
##
##   1. por fileira (y), de cima para baixo;
##   2. na fileira, por coluna (x), da esquerda para a direita;
##   3. na mesma célula, por camada: parede, o que pende dela, objeto.
##
## A parede não sai da própria célula: a do sul não alcança o móvel, e a do
## norte fica atrás dele. A coluna só desempata peças largas vizinhas.
##
## O chão não entra aqui. Piso, bordas e tapetes têm z_index negativo.
## Criaturas ordenam pelo centro da célula (pixel 16) e o cenário pelo pé
## (pixel 30): na mesma fileira, o cenário cobre quem está a oeste dele.

enum Layer { WALL, HANGING, PROP }

const TILE := 32
## Linha da célula em que o cenário se apoia.
const FOOT := 30.0
## Quanto cada coluna soma ao y de ordenação. O Godot só ordena por y: esta
## fração põe o x como desempate. Cabe na precisão do float32 (1/1024 em
## y = 9600) e, somada no mapa inteiro, não passa de 2 px: nunca troca a fileira.
const STEP := 1.0 / 512.0
## "+0,1": o que pende da parede herda a célula dela e vem logo depois.
const LAYER_STEP := 0.1

## Posição na fileira. Peça larga usa a coluna mais a leste da base.
static func key(column: int, layer := Layer.PROP) -> float:
	return column + layer * LAYER_STEP

## y de ordenação de um nó apoiado na célula. Quem usa isto em `position`
## desconta a diferença no desenho, para a arte não sair do lugar.
static func sort_y(cell: Vector2i) -> float:
	return cell.y * TILE + FOOT + cell.x * STEP

## Uma peça da fileira: ocupa as colunas `from` a `to`, e `draw` recebe o canvas.
static func item(from: int, to: int, layer: Layer, draw: Callable) -> Dictionary:
	return {"key": key(to, layer), "from": from, "to": to, "draw": draw}

## Ordena a fileira e a separa em trechos de colunas vizinhas. Cada trecho é um
## nó: nos vãos entram, pelo próprio y, os nós que não são do relevo (móvel do
## jogador, objeto de missão, baú, chama).
static func runs(items: Array) -> Array[Dictionary]:
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key)
	var out: Array[Dictionary] = []
	for i: Dictionary in items:
		if out.is_empty() or i.from > out[-1].to + 1:
			out.append({"from": i.from, "to": i.to, "items": []})
		out[-1].items.append(i)
		out[-1].to = maxi(out[-1].to, i.to)
	return out

## Desenha um trecho com coordenadas do mapa num nó posto em `sort_y`.
static func draw_run(canvas: Node2D, run: Dictionary) -> void:
	canvas.draw_set_transform(-canvas.position)
	for i: Dictionary in run.items:
		i.draw.call(canvas)
