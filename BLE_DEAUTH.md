# Módulo BLE Deauth + interface futurista preta/verde (Crowley Tool)

Este fork adiciona ao ESP32 Wi-Fi Penetration Tool um módulo de **flood de
advertising BLE** ("BLE deauth") controlado pela mesma AP de gerenciamento
(`Crowley` / `Crowley1-` em `192.168.4.1`), com uma interface preta e verde de
estilo futurista (glassmorphism + neon, com crédito "Created for Michael
Medellin" somente no rodapé).

## O que foi adicionado

| Arquivo | Função |
|---|---|
| `components/ble_deauth/` | Componente BLE (Bluedroid, BLE-only): flood randomizado nos canais 37/38/39 + payloads Apple, Samsung, Windows Swift Pair, Android Fast Pair, Flood e All. |
| `components/status_led/` | LED azul onboard (GPIO2, ativo alto): aceso enquanto houver ataque Wi-Fi (handshake/PMKID/DoS) ou flood BLE em execução; apagado em repouso, ao terminar ou ao parar. Ajuste `STATUS_LED_GPIO`/`STATUS_LED_ACTIVE_LEVEL` em `status_led.c` para placas com LED em outro pino. |
| `components/webserver/webserver.c` | Rota `/` (página inicial de escolha), `/wifi` (ferramenta Wi-Fi), `/ble` e `/ble/start`, `/ble/stop`, `/ble/status`. |
| `components/webserver/utils/home.html` | Página inicial futurista preta/verde (glass + neon) para escolher entre **WI-FI** e **BLUETOOTH**; crédito "Created for Michael Medellin" somente no rodapé. |
| `components/webserver/utils/index.html` | Página do módulo Wi-Fi (**WHOAMI WIFI**) no mesmo tema futurista, com navegação Início / Wi-Fi / Bluetooth, DoS sem limite, botão PARAR ATAQUE e mensagens de erro visíveis. |
| `components/webserver/utils/ble.html` | Página do módulo Bluetooth (**WHOAMI BLUETOOTH**) futurista e intuitiva: 3 passos, payload, intensidade, status ao vivo e console recolhível. |
| `preview/` | Prévia offline da interface (`node preview/build-preview.js` gera `inicio.html`, `wifi.html` e `bluetooth.html` com um mock do ESP32 para testar sem gravar). |
| `components/webserver/pages/page_home.h`, `page_index.h`, `page_ble.h` | Páginas acima comprimidas em gzip (geradas por `utils/build_pages.ps1`). |
| `sdkconfig.defaults` | Habilita Bluetooth em modo BLE-only + Bluedroid e define a rede `Crowley` / `Crowley1-`. |
| `partitions.csv` | Tabela de partições customizada com app de 1,5 MB (o Bluedroid não cabe nos 1 MB padrão). |
| `bin/` | Firmware já compilado (bootloader, tabela de partições, aplicação e imagem única `WHOAMI_ESP32_merged.bin`) pronto para gravar com esptool. |
| `apk/CrowleyTool.apk` | APK pronto do app Android **Crowley Tool** (WebView + tela offline). |
| `flash.ps1` | Script de gravação via esptool (Windows), detecta a porta do CH9102 automaticamente e aceita `-Erase` para apagar a flash inteira antes de gravar. Usa os binários de `build/` gerados por `idf.py build`. |
| `android-app/` | Código-fonte do app Android **Crowley Tool** (WebView + tela offline). O keystore de assinatura não é versionado. |

### Importante: o que "BLE deauth" faz de verdade

BLE **não tem frame de deautenticação**. Injetar `LL_TERMINATE_IND` numa
conexão existente exigiria sniffar a conexão (access address + CRC init) e
transmitir em link-layer bruto, o que o controlador do ESP32 de fábrica não
expõe. Então o módulo faz o que é possível no hardware:

- gera um **novo endereço estático aleatório a cada ciclo**;
- para/reinicia advertising não-conectável (`ADV_NONCONN_IND`) em alta
  frequência, forçando rajadas nos canais 37, 38 e 39;
- mantém o intervalo de advertising no mínimo da especificação (20 ms) nos
  níveis HIGH e INSANE;
- opcionalmente injeta payloads de popup (Apple Continuity, Samsung Easy
  Setup, Swift Pair, Fast Pair).

Efeito prático: congestiona os canais de advertising, atrapalha descoberta e
pareamento por perto e pode abrir popups de pareamento em celulares/PCs
próximos. **Não derruba de forma confiável conexões BLE já estabelecidas.**

O pacote de "crash" do iOS 17 **não** foi incluído de propósito.

## Intensidade e duração

| Nível | Nome | Ciclo stop/start | Intervalo de adv |
|---|---|---|---|
| 1 | LOW | 250 ms | 250 ms |
| 2 | MED | 100 ms | 100 ms |
| 3 | HIGH | 40 ms | 20 ms |
| 4 | INSANE | 12 ms | 20 ms |

**Não há limite de tempo.** Tanto o flood BLE quanto o ataque DoS de Wi-Fi
rodam indefinidamente até você clicar em **PARAR** / **PARAR ATAQUE** (ou até
resetar/desligar o ESP32). O DoS de Wi-Fi não usa mais timer de timeout; o
campo de timeout continua existindo apenas para os ataques de handshake e
PMKID.

## Como compilar (ESP-IDF 4.1)

> O firmware já foi **compilado com sucesso** com o ESP-IDF 4.1 (tag v4.1,
> commit `5ef1b390026270503634ac3ec9f1ec2e364e23b2`) dentro do WSL/Kali,
> sem erros nem avisos nos arquivos novos. Os binários em `build/` já estão
> atualizados com todas as alterações (`bootloader.bin`, `partition-table.bin`
> e `esp32-wifi-penetration-tool.bin`, ~1,2 MB) e `sdkconfig` já está gerado.
> Para regravar, use `flash.ps1` (seção seguinte) ou `idf.py -p COMx flash`.

Se quiser recompilar do zero no Windows, com o ESP-IDF 4.1 instalado, abra o
"ESP-IDF 4.1 CMD" (ou rode o `export.ps1` do IDF) e, dentro da pasta do projeto:

```powershell
# 1) garante que o sdkconfig.defaults novo será aplicado
Remove-Item sdkconfig -ErrorAction SilentlyContinue

# 2) limpa o build antigo (importante por causa dos binários pré-compilados)
idf.py fullclean

# 3) target e build
idf.py set-target esp32
idf.py build

# 4) gravar no ESP32 (troque COM5 pela sua porta)
idf.py -p COM5 flash monitor
```

No Linux/macOS:

```bash
rm -f sdkconfig
idf.py fullclean
idf.py set-target esp32
idf.py build
idf.py -p /dev/ttyUSB0 flash monitor
```

O `idf.py flash` grava bootloader, nova tabela de partições (`partitions.csv`)
e aplicação. Se você gravar só o `.bin` da aplicação manualmente, **use também
a nova tabela de partições**; a tabela antiga de 1 MB não comporta o firmware
com Bluetooth.

Para conferir as opções no `menuconfig` (opcional):

```
Component config -> Bluetooth -> [*] Bluetooth
  Bluetooth controller -> Bluetooth controller mode -> BLE Only
  Bluedroid Options -> [*] Bluedroid - Dual-mode, [*] Bluetooth Low Energy
Partition Table -> Custom partition table CSV (partitions.csv)
```

### Gravação rápida no Windows (sem ESP-IDF)

Com o ESP32 conectado por USB (driver USB-Serial CH9102/CP210x/CH340 instalado)
e o projeto já compilado (`idf.py build`), na pasta do projeto:

```powershell
powershell -ExecutionPolicy Bypass -File .\flash.ps1
# apagar a flash inteira (firmware antigo) antes de gravar o novo:
powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Erase
# ou, se precisar forçar a porta:
powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Erase -Port COM5
```

O script procura o esptool em `.flash-venv` (na pasta do projeto ou acima
dela) ou no Python do sistema; se faltar, instale com `pip install esptool`.
Ele detecta sozinho a porta do adaptador `USB-Enhanced-SERIAL CH9102` e grava:
`bootloader.bin` em `0x1000`, `partition-table.bin` em `0x8000` e
`esp32-wifi-penetration-tool.bin` em `0x10000` (modo `dio`, 40 MHz, tamanho
de flash detectado). Com `-Erase`, roda `erase-flash` antes de gravar. Se a
gravação falhar, segure o botão **BOOT** do ESP32, pressione **EN/RST** e
solte o BOOT para entrar em modo de download. Se o Windows mostrar o CH9102
com **erro 31** (ou a COM3 aparecer como "Serial Padrão por link Bluetooth"),
desconecte e reconecte o cabo USB do ESP32 e rode de novo.

Para ver a interface antes de gravar:

```powershell
node preview\build-preview.js
# abra preview\inicio.html no navegador (prévia offline com mock do ESP32)
```

Se editar `components/webserver/utils/ble.html` (ou `home.html`/`index.html`),
regere os headers antes de compilar:

```powershell
cd components\webserver\utils
powershell -ExecutionPolicy Bypass -File .\build_pages.ps1
```

## Como usar

1. Conecte no Wi-Fi **`Crowley`** (senha **`Crowley1-`**). Se o celular avisar
   que a rede não tem internet, escolha **manter conexão / usar mesmo sem
   internet**.
2. Abra `http://192.168.4.1` no navegador (ou use o app **Crowley Tool**).
   A página inicial mostra dois cartões: **WI-FI** (`/wifi`) e **BLUETOOTH**
   (`/ble`). O menu superior (Início / Wi-Fi / Bluetooth) permite trocar de
   módulo a qualquer momento.
3. No módulo **BLUETOOTH**: escolha o payload (Flood, Apple, Samsung, Windows,
   Android ou Todos), a intensidade (Baixo, Médio, Alto ou Insano) e toque em
   **INICIAR FLOOD**. O flood roda sem limite de tempo.
4. **PARAR FLOOD** interrompe na hora. No módulo **WI-FI**, escolha a rede alvo,
   o tipo de ataque, o método e toque em **INICIAR ATAQUE**; no DoS use
   **PARAR ATAQUE** para encerrar.

No ataque DoS de Wi-Fi (`ATTACK_TYPE_DOS`), o campo de timeout some da
interface e o ataque roda até você clicar em **PARAR ATAQUE** na tela de
execução (o botão envia `/reset`, que agora também interrompe o ataque em
andamento).

> **Atenção (DoS):** nos métodos `DEAUTH_ROGUE_AP` e `DEAUTH_COMBINE_ALL` o
> ESP32 clona o AP alvo e a rede de gerenciamento `Crowley` deixa de existir
> enquanto o ataque roda. Sem o timeout automático, o controle pelo navegador
> fica indisponível nesses dois métodos; para parar, será necessário resetar
> ou desligar o ESP32. O método `DEAUTH_BROADCAST` mantém a rede `Crowley` no
> ar, então o botão **PARAR ATAQUE** funciona normalmente.

## App Android (Crowley Tool)

O APK pronto fica em `apk/CrowleyTool.apk`. Ele é um wrapper WebView leve
(~66 KB):

- Ao abrir, carrega `http://192.168.4.1/` (a mesma página inicial de escolha
  Wi-Fi / Bluetooth).
- Se o ESP32 não estiver acessível, mostra uma tela offline no tema hacker
  com os passos: abrir o Wi-Fi do celular, conectar em **Crowley**
  (`Crowley1-`) e tocar em **TENTAR NOVAMENTE**.
- Compatível com Android 7.0+ (minSdk 24, targetSdk 34), assinado com chave
  própria. O keystore e a senha de assinatura **não** são versionados; guarde
  uma cópia privada do keystore para conseguir atualizar o app depois.

Para instalar: copie `apk/CrowleyTool.apk` para o celular, permita "instalar
de fontes desconhecidas" e instale. O código-fonte e o script de build ficam em
`android-app/` (`build_apk.sh`, sem Gradle: aapt2 + javac + d8 + apksigner).
Veja `android-app/README.md` para compilar definindo `KS_PASS`.

## Coexistência Wi-Fi + BLE

O ESP32 tem um único rádio de 2,4 GHz compartilhado entre Wi-Fi e Bluetooth.
A AP de gerenciamento permanece no ar (coexistência por software habilitada),
mas durante o flood a UI pode ficar lenta e o alcance/throughput da AP cai,
principalmente no nível INSANE. A pilha Bluetooth só é inicializada no
primeiro `/ble/start` (inicialização preguiçosa), então não consome RAM
enquanto o módulo BLE não é usado.

## Uso responsável

Este é um módulo de interferência de rádio (estilo negação de serviço). Use
somente em ambiente controlado, em dispositivos que você possui ou tem
autorização escrita para testar. No Brasil, interferir em comunicações de
rádio pode violar a Lei 4.117/1962 (Código Brasileiro de Telecomunicações) e
normas da Anatel; em outros países valem leis semelhantes.
