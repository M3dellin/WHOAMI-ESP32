# WHOAMI ESP32 // Crowley Tool

Firmware para **ESP32-WROOM-32 (4 MB)** baseado no
[ESP32 Wi-Fi Penetration Tool](https://github.com/risinek/esp32-wifi-penetration-tool)
de risinek, com interface web própria em tema preto/verde, módulo de flood de
advertising **BLE**, LED de status e app Android opcional.

> ⚠️ **Uso responsável:** este projeto é para estudo e testes de segurança em
> redes e dispositivos **próprios ou com autorização escrita**. Interferir em
> comunicações de rádio de terceiros é ilegal em vários países (no Brasil:
> Lei 4.117/1962 e normas da Anatel). Veja [Aviso legal](#aviso-legal).

## Recursos

- **Wi-Fi**
  - Captura de handshake WPA/WPA2 e geração de `.pcap` e `.hccapx`.
  - Captura de PMKID.
  - Ataques de deautenticação / negação de serviço (DoS) **sem limite de tempo**.
  - Métodos: `DEAUTH_ROGUE_AP`, `DEAUTH_BROADCAST`, `CAPTURE_ONLY` e
    `DEAUTH_COMBINE_ALL`.
- **Bluetooth (BLE)**
  - Flood de advertising não-conectável nos canais 37/38/39, com endereço
    aleatório novo a cada ciclo.
  - Payloads: `FLOOD`, `APPLE`, `SAMSUNG`, `WINDOWS`, `ANDROID` e `TODOS`.
  - Intensidades: `BAIXO`, `MÉDIO`, `ALTO` e `INSANO`.
- **Interface web** servida pelo próprio ESP32, com páginas:
  - `/` → **WHOAMI** (escolha Wi-Fi ou Bluetooth)
  - `/wifi` → **WHOAMI WIFI**
  - `/ble` → **WHOAMI BLUETOOTH**
- **LED azul** (GPIO2) aceso enquanto qualquer ataque/flood estiver rodando.
- **App Android** “Crowley Tool” (WebView + tela offline).
- **Prévia offline** da interface, sem precisar gravar o ESP32.

## Hardware e acesso

| Item | Valor |
|---|---|
| Placa | ESP32-WROOM-32 / ESP32-D0WD (4 MB de flash) |
| SDK | ESP-IDF 4.1 (alvo `esp32`) |
| Adaptador USB-Serial | CH9102 (também funciona com CP210x/CH340) |
| LED de status | LED azul onboard no **GPIO2**, ativo em nível alto |
| Rede de gerenciamento | SSID **`Crowley`** · senha **`Crowley1-`** |
| Endereço da interface | **http://192.168.4.1** |

Ao conectar na rede `Crowley`, se o celular/PC avisar que não há internet,
escolha **manter conexão / usar mesmo sem internet** — a rede é local do ESP32.

## Conteúdo do repositório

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
├── doc/                       # documentação teórica original
├── BLE_DEAUTH.md              # detalhes do módulo BLE e das mudanças da interface
├── flash.ps1                  # gravação via esptool no Windows (usa build/)
├── partitions.csv             # tabela de partições (app factory de 1,5 MB)
├── sdkconfig.defaults         # configuração padrão do projeto (BLE, AP, partições)
└── CMakeLists.txt
```

O que **não** é versionado: `build/`, `sdkconfig` gerado, `.flash-venv/`,
`_esptool_env/`, keystore e senha de assinatura do app. Veja `.gitignore`.

## Instalação rápida (firmware pronto)

Os binários em `bin/` já estão compilados. Escolha **uma** das opções:

### Opção A — imagem única (mais simples)

Grave `bin/WHOAMI_ESP32_merged.bin` no endereço `0x0`:

```bash
python -m esptool --chip esp32 -p COM5 -b 460800 write-flash -z --flash-mode dio --flash-freq 40m --flash-size detect 0x0 bin/WHOAMI_ESP32_merged.bin
```

### Opção B — arquivos separados

| Arquivo | Endereço |
|---|---|
| `bin/bootloader.bin` | `0x1000` |
| `bin/partition-table.bin` | `0x8000` |
| `bin/esp32-wifi-penetration-tool.bin` | `0x10000` |

```bash
python -m esptool --chip esp32 -p COM5 -b 460800 write-flash -z --flash-mode dio --flash-freq 40m --flash-size detect 0x1000 bin/bootloader.bin 0x8000 bin/partition-table.bin 0x10000 bin/esp32-wifi-penetration-tool.bin
```

Troque `COM5` pela porta da placa (no Linux/macOS algo como `/dev/ttyUSB0`).
Para apagar a flash antes, rode
`python -m esptool --chip esp32 -p COM5 erase-flash`.

Se a gravação não conectar: segure **BOOT**, aperte e solte **EN/RST**, solte
**BOOT** e tente de novo. No Windows, o CH9102 pode conflitar com a serial
Bluetooth na COM3; veja o manual em `docs/MANUAL_COMPLETO.pdf`.

### Opção C — `flash.ps1` (Windows, após compilar)

O script `flash.ps1` grava os arquivos gerados em `build/` (rode `idf.py build`
antes) e detecta a porta do CH9102 automaticamente:

```powershell
powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Port COM5
powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Erase -Port COM5
```

Ele precisa do `esptool` em `.flash-venv\Scripts\python.exe`, na pasta acima do
projeto, ou no Python do sistema (`pip install esptool`).

> **Manual completo:** [`docs/MANUAL_COMPLETO.pdf`](docs/MANUAL_COMPLETO.pdf)
> (ou [`MANUAL_COMPLETO.html`](docs/MANUAL_COMPLETO.html)) — instalação passo a
> passo, driver/erro 31, esptool, ESP Flash Download Tool, solução de problemas
> e uso de cada módulo. Resumo rápido: [`docs/LEIA-ME_PRIMEIRO.txt`](docs/LEIA-ME_PRIMEIRO.txt).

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

Depois abra `preview/inicio.html`, `preview/wifi.html` ou
`preview/bluetooth.html` no navegador. O mock simula o ESP32 (redes fictícias,
ataque Wi-Fi e flood BLE).

## App Android

O APK pronto está em [`apk/CrowleyTool.apk`](apk/CrowleyTool.apk). Ele apenas
carrega `http://192.168.4.1/`, então mudanças na interface do firmware aparecem
no app sem reconstruí-lo. O código-fonte e as instruções de build ficam em
[`android-app/`](android-app/README.md).

## LED de status

O LED azul onboard (GPIO2, ativo em nível alto) acende enquanto houver:

- ataque Wi-Fi em execução (handshake, PMKID ou DoS), **ou**
- flood BLE em execução.

Ele apaga em repouso, ao terminar o ataque ou ao tocar em **PARAR ATAQUE** /
**PARAR FLOOD**. Em DoS sem limite, permanece aceso até parar ou resetar o
ESP32. Para placas com LED em outro pino ou ativo baixo, ajuste
`STATUS_LED_GPIO` e `STATUS_LED_ACTIVE_LEVEL` em
`components/status_led/status_led.c`.

## Avisos importantes

### DoS de Wi-Fi sem timeout

O DoS roda até você parar. Nos métodos `DEAUTH_ROGUE_AP` e
`DEAUTH_COMBINE_ALL`, o ESP32 clona o AP alvo e a rede `Crowley` **deixa de
existir** durante o ataque; sem timeout, o controle pelo navegador não volta —
é preciso resetar (EN/RST) ou desligar o ESP32. O método `DEAUTH_BROADCAST`
mantém a rede `Crowley` no ar e pode ser parado pelo botão **PARAR ATAQUE**.

### O que o “BLE deauth” faz de verdade

BLE não possui um frame de deautenticação que o ESP32 consiga injetar em
conexões já estabelecidas. O módulo faz um **flood de advertising
não-conectável** nos canais 37/38/39, com endereço aleatório novo a cada ciclo,
e opcionalmente injeta payloads de popups de pareamento (Apple, Samsung,
Windows Swift Pair, Android Fast Pair). Isso congestiona os canais de
advertising e atrapalha descoberta/pareamento por perto, mas **não derruba de
forma confiável conexões BLE já estabelecidas**. Wi-Fi e BLE dividem o mesmo
rádio de 2,4 GHz: durante o flood, a rede `Crowley` pode ficar lenta.

Detalhes em [`BLE_DEAUTH.md`](BLE_DEAUTH.md).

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
