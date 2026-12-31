# Gameplay

O combate é de leitura: a criatura avisa, o jogador decide. Números exatos mudam; confira no arquivo citado.
O estudo que deu origem a estas regras está em [Análise das mecânicas](../analise-mecanicas/index.html).

## Movimento

- Grade de tiles de 32 px, **sem passo diagonal** (`Grid.ALLOW_DIAGONAL`). Uma criatura por tile.
- Projéteis e áreas não seguem a grade.
- Todo ponto do mapa fica no centro do tile: `célula × 32 + 16`.

## Aviso e resposta

- **Todo golpe corpo a corpo avisa.** Estilos em `data/swings.json`: preparo leve de 0,4 a 0,6 s; pesado de 0,8 a 1 s, a cada
  três ou quatro golpes, com 1,6 a 2 vezes o dano; depois a criatura fica exposta de 0,6 a 1,1 s.
- **Golpe que alcança** (investida, salto, puxão): começa dentro da tela, avisa por 0,8 s ou mais e quem erra fica exposto.
  Um por vez, mesmo em bando.
- **Andar resolve para quem lê cedo; a esquiva salva quem lê tarde.** Andar não pode virar fuga instantânea, nem a esquiva
  ser a única saída.
- **Nenhum pesado mata alguém de vida cheia** no nível da criatura.
- Nada importante depende só de som ou só de cor.

## Esquiva

- 2 tiles sem dano, 12 de vigor, recarga de 1 s (3 s sem vigor). Errar custa pouco, de propósito.
- **Esquiva perfeita**: no último 0,2 s do aviso. Não gasta vigor nem recarga e deixa o próximo golpe 50% mais forte por 2,5 s.
- **Contragolpe**: Corte Transpassante e Corte da Penumbra saem sozinhos no golpe padrão corpo a corpo depois da esquiva
  perfeita. Têm espaço próprio no menu, fora da barra.
- Recompensa ligada à esquiva perfeita é bem-vinda: o usuário gosta.

## Atacar tem custo

- **Alternar vale mais que segurar** (`scripts/combat/rhythm.gd`). O básico gasta vigor; a técnica que acerta devolve. Sem
  vigor, o básico sai com metade da força.
- **À distância também custa.** Faísca do Vento e Flecha Simples preparam 0,3 s com passo a 40%; Projétil Mágico, 0,35 s;
  Disparo, 0,8 s quase parado. Esquivar cancela.
- **Quem leva tiro de longe corre** até o atirador. Chefes não correm.
- Defesa nunca zera um golpe: golpe fraco só perde menos.
- **Poções** têm recarga de 9 s. Chefe abafa cura de magia, dreno e roubo de vida.
- Atordoar chefe em sequência não funciona: há 4 s de folga.

## Personagem

- **Sem classe fixa.** São 10 skills; o arquétipo só informa. Item não tem trava de classe nem exige nível.
- 10 pontos de skill na criação (até 5 em uma), 1 por nível, teto de 100. Cada ponto dá 5% no que a skill afeta.
- Skill cresce por ponto, não por uso.
- Morrer não tira nada hoje. Mudar isso é decisão do usuário.

## Roda única de talentos

Uma roda para todos, gerada por `tools/build_skill_wheel.py` em `data/perks/wheel.json`.

- 16 **origens** na borda. Você nasce em uma; as outras não são passagem. Só a Segunda Origem abre mais uma.
- **2 pontos por nível.** Os anéis abrem com 0, 10, 30, 70 e 120 pontos gastos.
- Custos: pequeno 1, notável 2, técnica 2 por rank (até 5), pedra-chave 3 (Segunda Origem, 5).

Regras para mexer:

1. **Todo talento serve à própria origem.** Quem dá bônus contra um estado só entra se a origem causa esse estado. O
   `--check` reprova o contrário.
2. **Talento reage a algo** (estado, reação, esquiva) sempre que puder, em vez de só somar porcentagem.
3. **Pedra-chave muda uma regra e tem preço.**
4. **Rotas curtas**: ninguém deve dar volta na roda para chegar à técnica do próprio tema.
5. **Técnicas de classes diferentes não se repetem.** Se parecem, mude o que uma delas faz.
6. Efeito novo precisa de rótulo e de lugar; habilidade nova precisa de nó. O gerador recusa o resto.
7. **A Corrente de Raios pode ficar sem recarga** com os quatro talentos do Feiticeiro. É intencional.

## Transformações e invocações

- **Transformação não ataca sozinha.** Os poderes das formas só reagem ao que o jogador faz ou sofre
  (`transmutation.gd`).
- **No máximo quatro invocações** (seis com a Voz da Legião), com ordem de atacar ou proteger. Vida e dano seguem os do
  dono e ficam abaixo dele: um exército não pode lutar pelo jogador.

## Estados e reações

Tudo passa por `scripts/combat/states.gd`. Efeito novo entra por `States.apply` ou pelo `element` do golpe; não crie nó próprio.

| Reação | Como acontece |
|---|---|
| Descarga | Raio em molhado: salta para vizinhos e atordoa |
| Estilhaço | Golpe pesado em gelado: dano ao redor |
| Combustão | Queimando e envenenado: explode |
| Banquete | Sombra em sangrando: cura quem bateu |
| Vapor | Fogo com gelo ou água: apaga e molha, e deixa poça |
| Fogo no mato | Fogo perto de arbusto: queima quem está perto |
| Água eletrificada | Raio em poça ou água |
| Nuvem em chamas | Fogo na Nuvem Tóxica: solta o dano que faltava |

- Valem nos dois sentidos; o jogador sofre versões mais fracas. A mesma reação espera 1,5 s para repetir.
- **Marcado** recebe 10% a mais.
- **Oito famílias** de criatura, com 25% a mais na fraqueza e 25% a menos na resistência. **Ninguém é imune.**
- **Manchas no chão** (gelo 4 s, poça 5 s) entram por `GroundPatch.touch`; no máximo seis. Magia com `element` já reage.

## Criaturas e mundo

- Perto da estrada o nível é o mínimo da faixa; no fundo é mais difícil.
- Espécie neutra só reage se atacada, mas é agressiva em masmorra.
- Trios têm papéis: escudo, tiro e canto.
- Criatura fácil demais incomoda. Antes de subir a vida, olhe o registro de luta; a floresta já subiu uma vez, e o resto
  também. **Não multiplique a vida de novo** sem conferir.
- Lendário é único por partida e vem de chefe forte ou baú marcado. As quatro lojas do Bastião só vendem comuns.

## Chefes e masmorras

- Dois golpes próprios por chefe, ensinados um de cada vez antes de se misturarem.
- Golpe forte avisa por 0,8 s ou mais. Nenhuma fase tem tempo morto maior que 8 s.
- Dá para vencer sozinho, com corpo a corpo, arco ou magia. Todo escudo tem uma saída que o jogador controla.
- Masmorra tem ritmo: entrada calma, campeão no meio, descanso e altar antes do chefe. Tentar de novo não refaz o caminho.

## Metas de balanceamento

A régua é `tools/sim_balance_v9.gd`, com nove builds e a leitura de quem esquiva:

| Medida | Meta |
|---|---|
| Criatura comum do mesmo nível | 3 a 6 s |
| Chefe | 45 a 90 s |
| Folga contra chefe (tempo de morrer ÷ tempo de matar) | 0,8 a 2,5, com duas poções |
| Parte do ataque básico no dano, no nível 50 | até 45% |
| Área nova contra a melhor equivalente | 0,45 a 1,5 vez |

- O simulador orienta; quem decide é o registro de luta do usuário (`lutas.csv`, na pasta do save, **só leitura**).
- Mudou dano, vida, custo ou recarga? Rode o simulador antes e depois.
- Desvios conhecidos estão em [pendências](../desenvolvimento/pendencias.md#balanceamento).

## Não validado jogando

O usuário aprovou jogando os golpes com aviso, a esquiva e o ritmo da Faísca do Vento. O resto passou só em teste e
simulador: a roda e as rotas novas, o peso do arco, ritmo de vigor, invocações, estados e reações, manchas, trios, golpes
que alcançam, chefes, altares, níveis e garantia de lendário.

Mudança de mecânica **pode quebrar saves antigos**: o usuário liberou. Avise quando acontecer.
