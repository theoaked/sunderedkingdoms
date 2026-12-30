# Solução de problemas

## Jogando

| Situação | Explicação |
|---|---|
| O personagem vira, mas não anda | O tile da frente está ocupado. Diagonal entre duas paredes também não passa |
| O ataque do clique mudou | O [ataque padrão](talentos-e-magias.md#ataques-básicos) foi trocado. Clique no slot dourado para escolher |
| Magias de flecha sumiram da barra | Elas pedem um arco na mão. Equipe um e voltam ao mesmo slot |
| Uma invocação sumiu | O tempo acabou, ela morreu ou você trocou de mapa |
| Portal ou cocheiro não mostra um destino | Só aparecem lugares já visitados |
| Mapa-múndi escuro | É a névoa das áreas não visitadas |
| Uma criatura está muito mais forte que o normal | O nível vem da região. Veja a placa |
| Morro rápido na Neve ou na Cratera | Elites exigem poção ou cura. Ponha pontos em Defesa ou Sagrada |
| Nunca cai lendário | Só de chefes de nível 60 ou mais e de dois baús da cratera, um de cada por save |
| A cor escolhida quase não aparece | A armadura cobre a túnica e o elmo cobre o cabelo |
| Subo de nível devagar | O multiplicador de XP começa em 25%. No modo de teste, ajuste em **Esc → Opções → Recursos de teste** |
| F8, F10, F11 ou F12 dão vantagens | O [modo de teste](../desenvolvimento/ambiente.md#modo-de-teste) está ligado |

## Controle

- Conecte o controle antes de abrir o jogo. No Windows, os do tipo Xbox funcionam direto.
- Mexa no analógico direito uma vez para a mira passar a segui-lo.
- Sem o botão `Share`, o minimapa muda com `N` no teclado.

## Saves antigos

- **Pouca vida ou mana depois de carregar**: a conversão devolve pontos de skill e de talento, que
  só contam depois de gastos. Abra as abas **Skills** e **Talentos**.
- **Magias antigas sumiram**: Redemoinho, Pisão, Tiro Triplo, Flecha Sagrada, Grito de Guerra e
  Pele de Ferro não estão em nenhum ramo. Procure equivalentes, como Turbilhão ou Disparo Múltiplo.
- **Comportamento estranho**: guarde uma cópia do arquivo e comece em outro espaço.

## Tela

- **Tremor de tela incomoda**: por enquanto só se desliga no projeto, em *Project Settings →
  Advanced → `game/vfx/screen_shake`*.

Problemas ao abrir o projeto no Godot estão em
[Ambiente de desenvolvimento](../desenvolvimento/ambiente.md#problemas-comuns).
