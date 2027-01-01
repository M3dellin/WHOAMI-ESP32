# WHOAMI ESP32 // Crowley Tool

Firmware para **ESP32-WROOM-32 (4 MB)** baseado no
[ESP32 Wi-Fi Penetration Tool](https://github.com/risinek/esp32-wifi-penetration-tool)
de risinek, com interface web própria em tema preto/verde, módulo de flood de
advertising **BLE**, LED de status e app Android opcional.

> ⚠️ **Uso responsável:** este projeto é para estudo e testes de segurança em
> redes e dispositivos **próprios ou com autorização escrita**. Interferir em
> comunicações de rádio de terceiros é ilegal em vários países (no Brasil:
> Lei 4.117/1962 e normas da Anatel). Veja [Aviso legal](#aviso-legal).

---

## Instalação

Esta seção explica como gravar o firmware pronto no ESP32 e começar a usar.
O guia detalhado, com driver, erro 31, ESP Flash Download Tool e solução de
problemas, está em [`docs/MANUAL_COMPLETO.pdf`](docs/MANUAL_COMPLETO.pdf).

### 1. O que você precisa

- Placa **ESP32-WROOM-32** com **4 MB de flash** (chip ESP32-D0WD).
- **Cabo USB de dados** (cabo só de carga não funciona).
- Windows 10/11 para o instalador automático `.bat`, ou Python 3 + `esptool`
  em Windows, Linux ou macOS.
- Driver USB-Serial do adaptador da placa: **CH9102** na maioria das placas
  (se a sua usar CP210x ou CH340, instale o driver correspondente).
- Celular ou PC com Wi-Fi para acessar a interface.
- Opcional: celular Android 7.0+ para o app **Crowley Tool**.

### 2. Baixar o projeto

- No GitHub, clique em **Code → Download ZIP** e extraia a pasta, **ou**
  clone o repositório:

  ```bash
  git clone https://github.com/M3dellin/WHOAMI-ESP32.git
  ```

- Mantenha a estrutura de pastas: os scripts de gravação procuram os binários
  em `bin/`.

### 3. Instalar o driver e conectar a placa

1. Conecte o ESP32 ao PC com o cabo USB de dados.
2. Abra o **Gerenciador de Dispositivos** (`Win + X` → Gerenciador de
   Dispositivos) e expanda **Portas (COM e LPT)**.
3. Deve aparecer `USB-Enhanced-SERIAL CH9102 (COMx)` com status OK. Anote a
   porta (ex.: `COM5`); ela pode mudar de um PC para outro.
4. Se aparecer um dispositivo desconhecido, instale o driver **CH9102** da WCH
   (ou o driver do seu adaptador CP210x/CH340). O manual em PDF tem o passo a
   passo e o ajuste de porta COM.
5. **Problema comum:** o Windows às vezes deixa a placa e a serial Bluetooth na
   mesma `COM3`, e o CH9102 fica com **erro 31**. Nesse caso, reconecte o cabo
   USB; se continuar, mude a placa para outra porta (ex.: `COM5`) em
   **Propriedades → Configurações da porta → Avançado**, ou desative
   temporariamente a serial Bluetooth no Gerenciador de Dispositivos.
6. **Não conectou?** Entre no modo de download: segure **BOOT**, aperte e solte
   **EN/RST**, solte **BOOT** e tente gravar de novo.

### 4. Gravar o firmware

Escolha **um** dos métodos abaixo. Os binários em `bin/` já estão compilados.

#### Método A — Windows, automático (recomendado)

1. Na pasta do projeto, dê **duplo clique em `GRAVAR_FIRMWARE.bat`**.
2. Na primeira vez, se o `esptool` não estiver instalado, o script cria a pasta
   `_esptool_env` e instala o `esptool` sozinho — precisa de internet e de
   **Python 3** instalado. Se faltar Python, instale de
   [python.org](https://www.python.org/downloads/) marcando
   **“Add python.exe to PATH”** e rode o `.bat` novamente.
3. O script detecta o CH9102/CP210x/CH340, grava bootloader + partições +
   aplicação a partir de `bin/` e reinicia a placa.
4. No final deve aparecer:

   ```text
   Firmware gravado com sucesso!
   ```

**Opções do gravador (linha de comando):**

| Comando | O que faz |
|---|---|
| `GRAVAR_FIRMWARE.bat` | Detecta a porta e grava bootloader + partições + aplicação. |
| `GRAVAR_FIRMWARE.bat -Port COM5` | Força a porta COM (use se a detecção automática escolher a errada). |
| `GRAVAR_FIRMWARE.bat -Erase` | Apaga a flash inteira antes de gravar (recomendado se vier de outro firmware). |
| `GRAVAR_FIRMWARE.bat -Merged` | Grava a imagem única `bin/WHOAMI_ESP32_merged.bin` em `0x0`. |
| `GRAVAR_FIRMWARE.bat -Baud 115200` | Usa velocidade menor (cabo/adaptador instável). |
| `GRAVAR_APAGANDO_TUDO.bat` | Atalho para `GRAVAR_FIRMWARE.bat -Erase`. |

Também é possível rodar direto pelo PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\ferramentas\gravar_firmware.ps1
powershell -ExecutionPolicy Bypass -File .\ferramentas\gravar_firmware.ps1 -Erase -Port COM5
```

#### Método B — manual com esptool (Windows, Linux ou macOS)

Instale o esptool (`pip install esptool`) e troque `COM5` pela porta da placa
(ex.: `/dev/ttyUSB0` no Linux). Escolha **uma** opção:

**B1. Imagem única (mais simples)** — grave `bin/WHOAMI_ESP32_merged.bin` em `0x0`:

```bash
python -m esptool --chip esp32 -p COM5 -b 460800 write-flash -z --flash-mode dio --flash-freq 40m --flash-size detect 0x0 bin/WHOAMI_ESP32_merged.bin
```

**B2. Arquivos separados** — grave cada arquivo no endereço correto:

| Arquivo | Endereço |
|---|---|
| `bin/bootloader.bin` | `0x1000` |
| `bin/partition-table.bin` | `0x8000` |
| `bin/esp32-wifi-penetration-tool.bin` | `0x10000` |

```bash
python -m esptool --chip esp32 -p COM5 -b 460800 write-flash -z --flash-mode dio --flash-freq 40m --flash-size detect 0x1000 bin/bootloader.bin 0x8000 bin/partition-table.bin 0x10000 bin/esp32-wifi-penetration-tool.bin
```

Para apagar a flash antes (opcional):

```bash
python -m esptool --chip esp32 -p COM5 erase-flash
```

No Linux, se der erro de permissão na porta serial, rode
`sudo usermod -aG dialout $USER`, faça logout/login e tente de novo.

#### Método C — ESP Flash Download Tool (Windows, interface gráfica)

1. Baixe o **ESP Flash Download Tool** na página de ferramentas da Espressif e
   abra `flash_download_tool.exe`.
2. Escolha **ESP32** e **Develop**.
3. Configure a flash: **SPI Speed 40 MHz**, **SPI Mode DIO**,
   **Flash Size 32 Mbit (4 MB)** (ou Detect).
4. Adicione os arquivos com os offsets da tabela acima **ou** use apenas
   `bin/WHOAMI_ESP32_merged.bin` em `0x0`. Marque as caixas dos arquivos.
5. Selecione a **COM** da placa, baud **460800** (se falhar, 115200) e clique em
   **START**.

> **Compilou o projeto?** Depois de `idf.py build`, o script `flash.ps1` grava os
> arquivos gerados em `build/` e também detecta a porta do CH9102:
>
> ```powershell
> powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Port COM5
> powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Erase -Port COM5
> ```
>
> Ele usa o esptool de `.flash-venv\Scripts\python.exe`, da pasta acima do
> projeto, ou do Python do sistema (`pip install esptool`). Para o firmware
> pronto, use os Métodos A ou B.

### 5. Primeiro uso

1. Após a gravação, o ESP32 reinicia sozinho. Em alguns segundos a rede Wi-Fi
   **`Crowley`** aparece.
2. Conecte no Wi-Fi **`Crowley`** com a senha **`Crowley1-`** (tem um hífen no
   final).
3. Se o celular/PC avisar que a rede **não tem internet**, escolha **manter
   conexão / usar mesmo sem internet** — é normal, a rede é local do ESP32.
4. Abra o navegador em **http://192.168.4.1** (use `http://`, não `https://`).
   Se não abrir, desative temporariamente os dados móveis (4G/5G).
5. Na tela **WHOAMI**, escolha **WI-FI** ou **BLUETOOTH**.

### 6. Instalar o app Android (opcional)

1. Envie [`apk/CrowleyTool.apk`](apk/CrowleyTool.apk) para o celular Android
   (cabo, WhatsApp, drive etc.).
2. Abra o arquivo e permita **instalar apps desconhecidos** para o app usado
   (gerenciador de arquivos/navegador).
3. Instale e abra o **Crowley Tool** com o celular conectado no Wi-Fi
   **`Crowley`**. Ele abre `http://192.168.4.1/` dentro de um WebView.
4. Se a placa não estiver acessível, o app mostra uma tela offline com
   instruções e o botão **TENTAR NOVAMENTE**.

O app é só uma “casca” WebView: mudanças na interface do firmware aparecem no
app sem precisar reconstruí-lo. Código-fonte em
[`android-app/`](android-app/README.md).

### 7. Problemas comuns na instalação

| Problema | Causa provável | Solução |
|---|---|---|
| `Nenhuma porta COM detectada` / script não acha a placa | Cabo só de carga, USB ruim ou driver ausente | Use cabo de dados, troque a porta USB, instale o driver CH9102 e confira o Gerenciador de Dispositivos. Force com `-Port COM5`. |
| CH9102 com **erro 31** | Conflito de COM com a serial Bluetooth | Reconecte o cabo; mude a placa para COM5 nas propriedades da porta; ou desative a serial Bluetooth. |
| `Write timeout` / `Failed to connect to ESP32` | Porta errada, conflito de COM ou placa fora do modo download | Confira a porta; segure BOOT, aperte e solte EN/RST, solte BOOT; rode `GRAVAR_APAGANDO_TUDO.bat`. |
| Gravação falha no meio | Cabo/energia instável ou baud alto | Troque o cabo/porta; use `GRAVAR_FIRMWARE.bat -Baud 115200 -Erase`. |
| Placa reinicia em loop | Fonte fraca ou tabela de partições antiga | Use USB direto no PC e grave com `GRAVAR_APAGANDO_TUDO.bat`. |
| Rede **Crowley** não aparece | Firmware não gravado ou placa reiniciando | Confira a mensagem de sucesso, pressione EN/RST, use fonte/USB estável. |
| Conecta no Wi-Fi mas a página não abre | Dados móveis ativos ou URL errada | Use `http://192.168.4.1`, desative dados móveis e aceite “manter conexão sem internet”. |
| Script pede Python / não instala o esptool | Python 3 ausente ou sem internet | Instale Python 3 marcando “Add python.exe to PATH”, ou use o Método B/C. |

Mais casos (incluindo DoS e BLE) estão no
[`docs/MANUAL_COMPLETO.pdf`](docs/MANUAL_COMPLETO.pdf) e no
[`docs/MANUAL_COMPLETO.html`](docs/MANUAL_COMPLETO.html). Resumo rápido:
[`docs/LEIA-ME_PRIMEIRO.txt`](docs/LEIA-ME_PRIMEIRO.txt).

---

## Usar o firmware

- **Tela inicial (`/`, WHOAMI):** escolha **WI-FI** ou **BLUETOOTH**.
- **WHOAMI WIFI (`/wifi`):** selecione a rede alvo, o tipo
  (`HANDSHAKE`, `PMKID` ou `DOS`), o método e toque em **INICIAR ATAQUE**.
  Handshake e PMKID têm tempo limite (padrão 60 s e 5 s); o DoS roda sem limite
  até **PARAR ATAQUE** ou reset. Ao terminar, baixe `.pcap` / `.hccapx` ou veja
  o PMKID capturado.
- **WHOAMI BLUETOOTH (`/ble`):** escolha o payload (`FLOOD`, `APPLE`,
  `SAMSUNG`, `WINDOWS`, `ANDROID`, `TODOS`), a intensidade (`BAIXO`, `MÉDIO`,
  `ALTO`, `INSANO`), toque em **INICIAR FLOOD** e depois em **PARAR FLOOD**.
- **LED azul (GPIO2):** acende enquanto um ataque Wi-Fi ou flood BLE está em
  execução e apaga ao parar/terminar. Em repouso fica apagado.
- **Prévia sem gravar:** rode `node preview/build-preview.js` e abra
  `preview/inicio.html`, `preview/wifi.html` ou `preview/bluetooth.html`.

### Avisos de uso

- **DoS sem timeout:** nos métodos `DEAUTH_ROGUE_AP` e `DEAUTH_COMBINE_ALL` o
  ESP32 clona o AP alvo e a rede **Crowley** deixa de existir durante o ataque.
  Como o DoS não tem tempo limite, o controle pelo navegador não volta; é
  preciso **resetar (EN/RST) ou desligar o ESP32**. O método
  `DEAUTH_BROADCAST` mantém Crowley no ar e para pelo botão **PARAR ATAQUE**.
- **BLE:** o “BLE deauth” é um flood de advertising não-conectável nos canais
  37/38/39, com endereço aleatório novo a cada ciclo e payloads de popups de
  pareamento. Ele congestiona os canais e atrapalha descoberta/pareamento por
  perto, mas **não derruba de forma confiável conexões BLE já estabelecidas**.
  Wi-Fi e BLE dividem o mesmo rádio 2,4 GHz; durante o flood a rede Crowley pode
  ficar lenta. Detalhes em [`BLE_DEAUTH.md`](BLE_DEAUTH.md).

---

## Recursos

- **Wi-Fi:** captura de handshake WPA/WPA2 (`.pcap` e `.hccapx`), captura de
  PMKID, deautenticação e DoS sem limite de tempo.
- **Bluetooth (BLE):** flood de advertising nos canais 37/38/39 com payloads
  Apple, Samsung, Windows Swift Pair, Android Fast Pair, Flood e Todos.
- **Interface web:** páginas WHOAMI, WHOAMI WIFI e WHOAMI BLUETOOTH servidas
  pelo ESP32, com tema preto/verde e crédito “Created for Michael Medellin” no
  rodapé.
- **LED de status** no GPIO2, **app Android** e **prévia offline**.

## Hardware e acesso

| Item | Valor |
|---|---|
| Placa | ESP32-WROOM-32 / ESP32-D0WD (4 MB de flash) |
| SDK | ESP-IDF 4.1 (alvo `esp32`) |
| Adaptador USB-Serial | CH9102 (também funciona com CP210x/CH340) |
| LED de status | LED azul onboard no **GPIO2**, ativo em nível alto |
| Rede de gerenciamento | SSID **`Crowley`** · senha **`Crowley1-`** |
| Endereço da interface | **http://192.168.4.1** |

Se o LED azul da sua placa usar outro pino ou for ativo baixo, ajuste
`STATUS_LED_GPIO` e `STATUS_LED_ACTIVE_LEVEL` em
`components/status_led/status_led.c` e recompile.

## Estrutura do repositório

```text
.
├── main/                      # ponto de entrada, wrapper de ataques Wi-Fi
├── components/                # wifi_controller, webserver, ble_deauth, status_led, etc.
│   └── webserver/utils/       # home.html, index.html, ble.html e build_pages.ps1
├── bin/                       # firmware pré-compilado (bootloader, partições, app, imagem única)
├── apk/CrowleyTool.apk        # app Android pré-compilado
├── android-app/               # código-fonte do app (sem keystore)
├── preview/                   # prévia offline da interface (HTML + build-preview.js)
├── docs/                      # manual completo (PDF/HTML) e leia-me
├── ferramentas/               # gravador automático (gravar_firmware.ps1)
├── GRAVAR_FIRMWARE.bat        # instalador automático para Windows
├── GRAVAR_APAGANDO_TUDO.bat   # instalador automático apagando a flash antes
├── doc/                       # documentação teórica original
├── BLE_DEAUTH.md              # detalhes do módulo BLE e das mudanças da interface
├── flash.ps1                  # gravação via esptool após compilar (usa build/)
├── partitions.csv             # tabela de partições (app factory de 1,5 MB)
├── sdkconfig.defaults         # configuração padrão do projeto (BLE, AP, partições)
└── CMakeLists.txt
```

O que **não** é versionado: `build/`, `sdkconfig` gerado, `.flash-venv/`,
`_esptool_env/`, keystore e senha de assinatura do app. Veja `.gitignore`.

## Compilar do código-fonte

Requer **ESP-IDF 4.1** (commit `5ef1b390026270503634ac3ec9f1ec2e364e23b2`).
Versões mais novas do IDF podem exigir ajustes.

```bash
# na raiz do repositório, com o ambiente ESP-IDF 4.1 carregado
idf.py set-target esp32
idf.py build
idf.py -p COM5 flash
```

- `sdkconfig.defaults` já define a rede `Crowley`/`Crowley1-`, o Bluetooth em
  modo BLE-only + Bluedroid e a tabela de partições customizada.
- O `sdkconfig` local é gerado no build e não vai para o Git.
- Se mudar a tabela de partições em um build antigo, rode `idf.py fullclean`
  antes de compilar.

### Editar a interface web

As páginas ficam em `components/webserver/utils/` (`home.html`, `index.html`,
`ble.html`) e são embutidas comprimidas em `components/webserver/pages/page_*.h`.
Depois de editar qualquer HTML, regenere os headers **antes** de compilar:

```powershell
powershell -ExecutionPolicy Bypass -File .\components\webserver\utils\build_pages.ps1
```

Para ver a interface sem gravar (Node.js):

```bash
node preview/build-preview.js
```

## Android

O APK pronto está em [`apk/CrowleyTool.apk`](apk/CrowleyTool.apk). O código-fonte
e as instruções para compilar (sem Gradle, usando `KS_PASS` para a senha do
keystore) ficam em [`android-app/README.md`](android-app/README.md). O keystore
de assinatura não é versionado.

## Aviso legal

Este firmware inclui ferramentas de teste de segurança ofensiva
(deautenticação Wi-Fi, captura de handshake/PMKID, negação de serviço e
flood/popups de advertising BLE). Use **somente** em equipamentos próprios ou em
ambientes controlados com **autorização escrita** do responsável (laboratório,
pentest contratado, estudo isolado).

- No Brasil, interferir em comunicações de rádio pode violar a **Lei
  4.117/1962** e normas da **Anatel**; outros países têm leis equivalentes.
- Não use o DoS em redes públicas, de vizinhos ou de empresas sem autorização.
- Não use o flood BLE em locais com muita gente (shoppings, eventos,
  transporte).
- Os autores e contribuidores não se responsabilizam por uso indevido. Você é
  o único responsável pelo uso.

## Créditos e licença

- Projeto original: **risinek — ESP32 Wi-Fi Penetration Tool** (MIT, veja
  [`LICENSE`](LICENSE)).
- Fork, interface WHOAMI, módulo BLE, LED de status e app Android:
  **Created for Michael Medellin** (crédito exibido no rodapé das três páginas
  da interface).
- Código licenciado sob **MIT**; mantenha o aviso de copyright original.
