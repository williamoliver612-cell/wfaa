# WF Desk — modo desktop para iPhone

Liga o iPhone num monitor e abre uma área de trabalho em 1080p no estilo macOS.
O iPhone vira touchpad e teclado.

## O que tem

- **Barra de menus** no topo: menu "WF" (Launchpad, Mostrar Área de Trabalho, Fechar
  Todas as Janelas, Ajustes), app ativo, bateria, Wi‑Fi, data e hora.
- **Dock** com ampliação ao passar o cursor, nome do app, ponto nos apps abertos.
- **Launchpad** com todos os apps.
- **Janelas estilo Safari**: botões vermelho/amarelo/verde, voltar/avançar e barra
  de endereço central. Arraste pela barra de título; encoste no topo para ampliar;
  redimensione pelo canto inferior direito.
- **Ícones oficiais** dos sites, baixados e guardados em cache automaticamente.
- **Widgets**: Relógio, Calendário, Clima, Bateria do iPhone e Notas. Arraste para mover.
- **Papel de parede**: 6 opções próprias ou uma foto do iPhone.
- **Sessão salva**: janelas abertas (e a página em que estavam), posições, widgets,
  Dock e papel de parede voltam como estavam na próxima abertura. Os logins dos sites
  também ficam salvos.

## Controles no iPhone

| Gesto | Ação |
|---|---|
| Deslizar 1 dedo | Move o cursor |
| Tocar | Clique |
| 2 dedos | Rolar a página |
| Segurar e arrastar | Mover janela ou widget / redimensionar janela |
| Botão Launchpad | Abre/fecha o Launchpad |
| Botão Voltar | Volta a página na janela da frente |
| Botão Teclado | Abre o teclado (também abre sozinho ao clicar em campo de texto) |
| Botão Ajustes | Papel de parede, widgets, Dock, sites, velocidade do cursor |

## Adicionar apps

- Pelo iPhone: **Ajustes → Adicionar site ou app web** (o ícone oficial vem sozinho).
- No código: lista em `Sources/AppCatalog.swift`.

## Gerar e instalar

1. Envie as alterações pelo GitHub Desktop (Commit + Push origin).
2. GitHub → **Actions** → a execução "Gerar IPA" roda sozinha.
3. Baixe **WFDesk-ipa** em *Artifacts* e instale o `WFDesk.ipa` pelo Sideloadly.

## Limitações

- O app precisa ficar aberto no iPhone; se sair, o monitor volta a espelhar.
- Os ícones vêm do serviço de favicons do Google; sites sem ícone em boa resolução
  ficam com um ícone genérico colorido.
- Arrastar elementos dentro dos sites e clique direito ainda não existem.
