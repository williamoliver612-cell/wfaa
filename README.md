# WF Desk — modo desktop para iPhone

Liga o iPhone num monitor e abre uma área de trabalho em 1080p, com menu Iniciar,
barra de tarefas, atalhos e janelas. O iPhone vira touchpad e teclado.

## Como funciona

- **Apps horizontais** (YouTube, Gmail, Drive, Docs, Canva, WhatsApp, Meta Business,
  Google Ads, Maps, Spotify, Navegador): abrem em tela cheia, na versão desktop do site.
- **Apps verticais** (Instagram, TikTok): abrem numa janela em pé, na versão mobile.
- Cada "app" é a versão web do serviço. Apps nativos do iPhone não aparecem no monitor
  (o iOS não permite).

### Controles no iPhone

| Gesto | Ação |
|---|---|
| Deslizar 1 dedo | Move o cursor |
| Tocar | Clique |
| 2 dedos | Rolar a página |
| Segurar e arrastar | Mover janela (pela barra de título) ou redimensionar (canto inferior direito) |
| Arrastar janela até o topo | Maximizar |
| Botão Teclado | Abre o teclado (também abre sozinho ao clicar num campo de texto) |

Teclado e mouse Bluetooth também funcionam como teclado.

### Adicionar ou remover apps

Edite a lista em `Sources/AppCatalog.swift`. Use `.portrait` no final para apps que
devem abrir em janela vertical.

## Gerar o app (sem Mac)

1. Crie um repositório **privado** no GitHub e envie esta pasta inteira
   (incluindo a pasta `.github`).
2. Vá em **Actions → Gerar IPA → Run workflow** (ou faça qualquer envio na branch `main`).
3. Quando terminar (5–10 min), abra a execução e baixe **WFDesk-ipa** em *Artifacts*.
   Descompacte o .zip para obter o `WFDesk.ipa`.

## Instalar no iPhone (Sideloadly, Windows)

1. Instale **iTunes** e **iCloud** do site da Apple (não da Microsoft Store) e o **Sideloadly**.
2. Conecte o iPhone no cabo e toque em **Confiar**.
3. Arraste o `WFDesk.ipa` no Sideloadly, digite seu Apple ID e clique em **Start**.
4. No iPhone: **Ajustes → Privacidade e Segurança → Modo de Desenvolvedor** (ative e reinicie)
   e **Ajustes → Geral → VPN e Gerenciamento de Dispositivo → Confiar**.

Com Apple ID gratuito, o app expira em 7 dias: basta repetir o passo 3.

## Uso

1. Abra o WF Desk no iPhone.
2. Conecte o adaptador USB-C → HDMI no monitor.
3. A área de trabalho aparece no monitor. Mantenha o app aberto no iPhone
   (a tela do iPhone não apaga enquanto o monitor estiver conectado).

## Limitações conhecidas

- O app precisa ficar aberto no iPhone. Se for para a tela inicial, o monitor volta a espelhar.
- Alguns sites podem recusar login dentro de apps (principalmente Google). Se acontecer,
  faça login pelo app "Navegador".
- Arrastar elementos dentro dos sites (drag-and-drop) e clique direito ainda não existem.
