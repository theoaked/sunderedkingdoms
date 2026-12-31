# Primeiros passos

Do menu inicial até a primeira cidade. Para instalar e abrir o jogo, veja o
[README](../../README.md#jogar).

## Menu inicial

| Opção | O que faz |
|---|---|
| **Novo jogo** | Mostra a abertura (`Esc` pula) e vai para a criação de personagem. Não apaga partidas salvas |
| **Carregar** | Lista os personagens salvos, até dez. Também apaga saves |
| **Áudio** | Volumes de geral, música, efeitos, menus e ambiente |
| **Idioma: Português** | Troca para inglês (e **Language: English** volta). Vale para todos os saves e só muda por aqui |

## Criar o personagem

Não existe classe. Você distribui **10 pontos em 10 skills** e o jogo mostra com
qual arquétipo o resultado se parece.

1. **Nome**: até 16 letras. Vazio vira "Viajante". No controle, `A` no campo abre
   um quadro de letras. Para mudar depois: `Esc` → **Opções** →
   **Recursos de teste** → **Mudar o nome**.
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

## Instalar e atualizar

O iniciador verifica a última versão no GitHub, baixa se houver uma nova e abre o jogo. Só
ele precisa ser baixado à mão.

- **Windows**: dê dois cliques em `Sundered_Kingdoms.bat`. Na primeira vez o Windows pode avisar
  que não conhece o arquivo: *Mais informações → Executar assim mesmo*.
- **Linux**: `chmod +x Sundered_Kingdoms.sh` uma vez, depois abra por ele.
- **Steam Deck**: adicione `Sundered_Kingdoms.sh` como jogo de fora da Steam. O atalho não muda
  mais quando sai versão nova.

O jogo fica na pasta `sundered_kingdoms`, ao lado do iniciador, e a versão antiga sai quando a
nova termina de baixar. **Os saves ficam em outro lugar e não são tocados.** Sem internet, abre
a versão instalada. Download interrompido continua na próxima vez.

## Chegando ao mundo

A partida começa em **Lenhafria**, um vilarejo a sudoeste do **Bastião do
Carvalho**: a carroça em que você viajava quebrou o eixo. Fale com a **Carreteira
Zinnia**, ao lado da estrada. As seis primeiras missões ensinam o jogo e abrem
a história principal, que segue no Bastião com uma carta:

| Missão | Com quem | O que apresenta |
|---|---|---|
| O eixo partido | Carreteira Zinnia | Andar, conversar e interagir |
| Dentes na carga | Carreteira Zinnia | Equipar, travar a mira, atacar e saquear |
| Fôlego e juízo | Moradora Claire | Poção, habilidade e talento |
| Cauda também é moeda | Lenhador Bruce | Vender e comprar |
| A carta de Lenhafria | Carreteira Zinnia | Mapa e a viagem até o Bastião: o Guarda Edmund lê a carta e manda a última página ao Mestre Arcano Merrick |
| O cavalo que sobrou | Nico, no Estábulo do Toco | A primeira montaria: **Soneca**, 30% mais rápido que a pé. Começa no meio da carta |

**O eixo partido**, **Dentes na carga**, **A carta de Lenhafria** e **O cavalo que sobrou** são da
história principal (em ciano): sem a carta, Merrick não oferece **Três runas mudas**. As outras
duas são opcionais. Quem já entregou a carta ainda pode voltar a Nico e ganhar o cavalo. A estrada sai pelo norte e segue para leste até o Bastião.

## Salvar e carregar

- **Esc** pausa e abre a aba **Sistema** do menu: continuar, salvar, carregar, opções, voltar ao início.
- Cabem **dez personagens**. Cada um tem **um save manual e até três automáticos**.
- **Salvar** e **F5** gravam o save manual do personagem. No primeiro save, ele ocupa
  um espaço livre; com a lista cheia, você escolhe quem sai.
- O **save automático** acontece a cada 5 minutos de jogo, sem contar a pausa. Em
  combate, espera a luta acabar (no máximo 2 minutos). O quarto toma o lugar do mais velho.
- **F9** volta ao save manual ou, se não houver, ao automático mais novo.
- Em **Carregar**, escolha o personagem e depois o save. **Apagar** tira um save ou o
  personagem inteiro, sem volta.
- Não ficam no save: criaturas vivas, corpos, recargas, bônus temporários e itens
  soltos no chão.

Os arquivos ficam em `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`, como
`save_slot_1.json` a `save_slot_10.json`; os automáticos são `save_slot_1_auto_1.json` (o mais
novo) a `_auto_3.json`. Saves de versões anteriores são
convertidos ao carregar. O arquivo convertido não abre em versões antigas do jogo,
então guarde uma cópia se pretende voltar.

## Opções

Em **Esc → Opções**, valem para todas as partidas:

- **Mostrar mira**: sem ela, o cursor normal continua disponível.
- **Tremor e pausa nos golpes**: desligue se o tremor da câmera ou a pausa da esquiva perfeita
  incomodar.
- **Campo de visão**: de 50% a 150%. Acima de 100% a câmera se afasta e cabe mais mapa na
  tela; abaixo, ela se aproxima.
- **Andar com o mouse** (desligado no começo): veja os
  [controles](controles.md#andar-com-o-mouse).
- **Vídeo** (também no menu inicial): escolha e confirme em **Aplicar**.
  - **Modo de tela**: tela cheia, janela sem bordas (ocupa a tela inteira e troca de programa
    sem piscar) ou janela.
  - **Proporção**: automática (a da sua tela), 16:9, 16:10, 21:9 ou 4:3. Telas mais largas ou
    mais altas mostram mais mapa. Se a proporção não for a da tela, sobram tarjas pretas.
  - **Resolução**: a do desenho do jogo. **Automática** usa a da tela e é a mais nítida; uma
    menor pesa menos e é ampliada. No modo janela, é também o tamanho da janela. A lista só
    traz as que cabem no seu monitor.
- **Áudio**: em 0% a categoria fica muda. A música tem volume próprio: cada lugar tem a sua, que dá vez à de
  combate ou à de chefe e volta uns segundos depois da luta.

**Recursos de teste** reúne o que mexe no ritmo e nas regras. Só aparece com o modo de
teste ligado:

- **Multiplicador de XP**: de 5% a 1000%, de 5% em 5%. O padrão é **100%**.
- **Godmode**, **Revelar todo o mapa**, **Mudar o nome**, ouro, pontos, níveis, lendários e ferramentas.

Veja [Ambiente de desenvolvimento](../desenvolvimento/ambiente.md#modo-de-teste).
