# Primeiros passos

Do menu inicial até a primeira cidade. Para instalar e abrir o jogo, veja o
[README](../../README.md#como-rodar).

## Menu inicial

| Opção | O que faz |
|---|---|
| **Novo jogo** | Abre a criação de personagem. Não apaga partidas salvas |
| **Carregar** | Lista os três espaços de save |
| **Áudio** | Volumes de geral, efeitos, menus e ambiente |
| **Idioma: Português** | Troca para inglês (e **Language: English** volta). Vale para todos os saves e só muda por aqui |

## Criar o personagem

Não existe classe. Você distribui **10 pontos em 10 skills** e o jogo mostra com
qual arquétipo o resultado se parece.

1. **Nome**: até 16 letras. Vazio vira "Viajante". No controle, `A` no campo abre
   um quadro de letras. Para mudar depois: `Esc` → **Mudar o nome**.
2. **Aparência**: cor de pele, cabelo e roupa. A prévia anda e gira; marque **Ver
   equipamento inicial** para ver o kit no boneco.
3. **Skills**: `−`/`+` em cada uma, no máximo 5 pontos por skill. **Sugestão**
   preenche com o perfil de um arquétipo e **Limpar** zera.
4. **Seu estilo**: arquétipo mais parecido, vida, mana, vigor e kit inicial.
5. **Começar aventura** libera quando os 10 pontos estiverem gastos.

O que cada skill faz está em [Personagem](personagem.md).

### Aparência

| Cabelo | 6 (Castanho, Preto, Loiro, Ruivo, Castanho-claro, Grisalho) | o cabelo (aparece quando não há elmo) |
| Roupa | 5 (Linho, Vermelha, Azul, Verde, Preta) | a túnica e a calça iniciais |

- A **prévia** anda e gira nas 4 direções. Marque **"Ver equipamento
  inicial"** para ver o boneco com o kit que sai das suas skills.

As peças equipadas não mudam de cor. Como a armadura inicial cobre a túnica e o
elmo cobre o cabelo, as cores aparecem mais quando você tira essas peças.

### Kit inicial

- A **skill mais alta** dá a arma, o ataque padrão e as magias da barra.
- A **segunda mais alta** dá peças de armadura, escudo ou elmo e itens.
- Todos começam com **Cura** na barra e 2 Poções de Cura Pequenas.
- Alguns arquétipos têm arma e ataque próprios:

  **Cura** na barra e 2 Poções de Cura Pequenas.
- **Kit do arquétipo** (v14, `kit` em `data/archetypes.json`): quando o
  arquétipo mostrado é um destes, a arma e o ataque padrão são os dele, em
  vez dos da skill mais alta. Os outros seguem só o kit da skill.

## Chegando ao mundo

A partida começa em **Lenhafria**, um vilarejo a sudoeste do **Bastião do
Carvalho**: a carroça em que você viajava quebrou o eixo. Fale com a **Carreteira
Zinnia**, ao lado da estrada. As cinco primeiras missões ensinam o jogo e terminam
com uma carta para o Guarda do Bastião:

| Missão | Com quem | O que apresenta |
|---|---|---|
| O eixo partido | Carreteira Zinnia | Andar, conversar e interagir |
| Dentes na carga | Carreteira Zinnia | Equipar, travar a mira, atacar e saquear |
| Fôlego e juízo | Moradora Claire | Poção, habilidade e talento |
| Cauda também é moeda | Lenhador Bruce | Vender e comprar |
| A carta de Lenhafria | Carreteira Zinnia | Haras, mapa e a viagem até o Guarda do Bastião |

Nenhuma é obrigatória. A estrada sai pelo norte e segue para leste até o Bastião.

## Salvar e carregar

- **Esc** abre a pausa: continuar, salvar, carregar, opções, voltar ao início.
- Há **três espaços** independentes. Salvar por cima de outro pede confirmação.
- **F5** salva no espaço ativo (no primeiro save, abre a escolha) e **F9** recarrega.
- Não há salvamento automático: salve antes de sair.
- Não ficam no save: criaturas vivas, corpos, recargas, bônus temporários e itens
  soltos no chão.

Os arquivos ficam em `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`, como
`save_slot_1.json` a `save_slot_3.json`. Saves de versões anteriores são
convertidos ao carregar. O arquivo convertido não abre em versões antigas do jogo,
então guarde uma cópia se pretende voltar.

## Opções

Em **Esc → Opções**, valem para todas as partidas:

- **Mostrar mira**: sem ela, o cursor normal continua disponível.
- **Multiplicador de XP**: de 5% a 1000%, de 5% em 5%. O padrão é **25%** (100 de XP
  de combate ou missão rendem 25).
- **Áudio**: em 0% a categoria fica muda. O jogo tem efeitos e ambientes, sem música.

Com o modo de teste ligado aparecem também godmode, mapa revelado e recursos de
teste. Veja [Ambiente de desenvolvimento](../desenvolvimento/ambiente.md#modo-de-teste).
