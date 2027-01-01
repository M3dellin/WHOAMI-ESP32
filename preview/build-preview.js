/*
 * Gera previas locais (offline) da interface nova em preview/:
 *   inicio.html, wifi.html, bluetooth.html
 *
 * As paginas sao copias dos HTMLs reais de components/webserver/utils, com:
 *   - links de navegacao apontando para os arquivos locais;
 *   - um mock de XMLHttpRequest (simula o ESP32) para a previa ser interativa;
 *   - selo "preview" no topo.
 *
 * Uso:  node preview/build-preview.js
 */
'use strict';

const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const utils = path.join(root, 'esp32-wifi-penetration-tool-master', 'components', 'webserver', 'utils');

/* ------------------------------ mock Wi-Fi ------------------------------ */
const wifiMock = `
(function(){
  'use strict';
  var state = 0, atkType = 2, runningSince = 0, timeoutSec = 0, resultContent = null;
  var APS = [
    ['Casa_Michael',   'A4:2B:8C:11:9F:01', -47],
    ['Vizinha_5G',     '7C:8B:CA:52:1D:7E', -66],
    ['Cafe_Central',   'F0:9F:C2:3A:64:B8', -73],
    ['LAB_WIFI',       '2C:3A:E8:0B:7D:19', -56],
    ['AndroidAP_2048', 'D8:3A:DD:44:9E:C2', -80]
  ];
  function hexToBytes(mac){ return mac.split(':').map(function(h){ return parseInt(h, 16); }); }
  function encodeApList(){
    var buf = new ArrayBuffer(APS.length * 40);
    var u8 = new Uint8Array(buf);
    for (var i = 0; i < APS.length; i++) {
      var off = i * 40, name = APS[i][0];
      for (var j = 0; j < 32; j++) u8[off + j] = j < name.length ? name.charCodeAt(j) : 32;
      var mac = hexToBytes(APS[i][1]);
      for (var b = 0; b < 6; b++) u8[off + 33 + b] = mac[b];
      u8[off + 39] = 255 + APS[i][2];
    }
    return buf;
  }
  function makePmkid(){
    var ssid = 'Casa_Michael';
    var pmkid = [0x8f,0x2a,0x41,0xc7,0x19,0x6b,0xd0,0x54,0xe3,0x91,0x77,0x0c,0xa5,0x62,0x3e,0xbd];
    var buf = new ArrayBuffer(6 + 6 + 1 + ssid.length + pmkid.length);
    var u8 = new Uint8Array(buf), p = 0, i;
    var macAp = hexToBytes(APS[0][1]), macSta = hexToBytes('6E:41:9C:22:B0:3F');
    for (i = 0; i < 6; i++) u8[p++] = macAp[i];
    for (i = 0; i < 6; i++) u8[p++] = macSta[i];
    u8[p++] = ssid.length;
    for (i = 0; i < ssid.length; i++) u8[p++] = ssid.charCodeAt(i);
    for (i = 0; i < pmkid.length; i++) u8[p++] = pmkid[i];
    return u8;
  }
  function statusBuf(){
    if (state === 1 && timeoutSec > 0 && (Date.now() - runningSince) / 1000 >= timeoutSec) {
      state = 2;
      if (atkType === 2) resultContent = makePmkid();
    }
    var size = (resultContent && state === 2) ? resultContent.length : 0;
    var buf = new ArrayBuffer(4 + size);
    var u8 = new Uint8Array(buf);
    u8[0] = state; u8[1] = atkType;
    u8[2] = size & 0xff; u8[3] = (size >> 8) & 0xff;
    if (size) u8.set(resultContent, 4);
    return buf;
  }
  function FakeXHR(){
    this.method = 'GET'; this.url = ''; this.responseType = ''; this.response = null; this.responseText = '';
    this.status = 0; this.timeout = 0; this.onload = null; this.onerror = null; this.ontimeout = null;
  }
  FakeXHR.prototype.open = function(method, url){
    this.method = method;
    this.url = String(url).replace(/^https?:\\/\\/[^/]+/, '').split('?')[0];
  };
  FakeXHR.prototype.setRequestHeader = function(){};
  FakeXHR.prototype.send = function(body){
    var self = this;
    setTimeout(function(){
      try {
        if (self.url === '/status') {
          self.status = 200;
          self.response = self.responseType === 'arraybuffer' ? statusBuf() : '';
          if (self.onload) self.onload();
        } else if (self.url === '/ap-list') {
          self.status = 200;
          self.response = encodeApList();
          if (self.onload) self.onload();
        } else if (self.url === '/run-attack') {
          var u8 = new Uint8Array(body || new ArrayBuffer(4));
          atkType = u8[1]; timeoutSec = u8[3]; runningSince = Date.now(); state = 1; resultContent = null;
          self.status = 200; if (self.onload) self.onload();
        } else if (self.url === '/reset') {
          state = 0; timeoutSec = 0; resultContent = null;
          self.status = 200; if (self.onload) self.onload();
        } else {
          self.status = 404; if (self.onerror) self.onerror();
        }
      } catch (err) { self.status = 500; if (self.onerror) self.onerror(); }
    }, self.url === '/status' ? 15 : 90);
  };
  window.XMLHttpRequest = FakeXHR;
})();
`;

/* ------------------------------ mock BLE ------------------------------ */
const bleMock = `
(function(){
  'use strict';
  var NAMES = ['FLOOD','APPLE','SAMSUNG','WINDOWS','ANDROID','TODOS'];
  var RATE = { 1: 4, 2: 10, 3: 25, 4: 80 };
  var st = { running: false, mode: 1, intensity: 2, startedAt: 0, elapsed: 0, adv0: 0 };
  function snapshot(){
    var elapsed = st.running ? (Date.now() - st.startedAt) / 1000 : st.elapsed;
    var el = Math.floor(Math.max(0, elapsed));
    var adv = st.adv0 + (st.running ? Math.floor(Math.max(0, elapsed) * (RATE[st.intensity] || 10)) : 0);
    return {
      running: st.running, mode: st.mode, mode_name: NAMES[st.mode] || 'APPLE',
      intensity: st.intensity, adv: adv, elapsed: el,
      heap: 186000 - ((adv * 7) % 900)
    };
  }
  function FakeXHR(){
    this.method = 'GET'; this.url = ''; this.responseType = ''; this.response = null; this.responseText = '';
    this.status = 0; this.timeout = 0; this.onload = null; this.onerror = null; this.ontimeout = null;
  }
  FakeXHR.prototype.open = function(method, url){ this.method = method; this.url = String(url).split('?')[0]; };
  FakeXHR.prototype.setRequestHeader = function(){};
  FakeXHR.prototype.send = function(body){
    var self = this;
    setTimeout(function(){
      if (self.url === '/ble/status') {
        self.status = 200;
        self.responseText = JSON.stringify(snapshot());
        if (self.onload) self.onload();
      } else if (self.url === '/ble/start') {
        if (st.running) { self.status = 409; }
        else {
          var u8 = new Uint8Array(body || new ArrayBuffer(2));
          st.mode = u8[0] || 0; st.intensity = u8[1] || 2;
          st.running = true; st.startedAt = Date.now(); st.elapsed = 0; st.adv0 = 0;
          self.status = 200;
        }
        if (self.onload) self.onload();
      } else if (self.url === '/ble/stop') {
        if (st.running) {
          var elapsed = Math.max(0, (Date.now() - st.startedAt) / 1000);
          st.elapsed = elapsed;
          st.adv0 = st.adv0 + Math.floor(elapsed * (RATE[st.intensity] || 10));
          st.running = false;
        }
        self.status = 200; if (self.onload) self.onload();
      } else {
        self.status = 404; if (self.onerror) self.onerror();
      }
    }, 50);
  };
  window.XMLHttpRequest = FakeXHR;
})();
`;

function rewriteLinks(html) {
  return html
    .replace(/href="\/wifi"/g, 'href="wifi.html"')
    .replace(/href="\/ble"/g, 'href="bluetooth.html"')
    .replace(/href="\/"/g, 'href="inicio.html"');
}

function markPreview(html) {
  return html.replace('<span class="ver">v2.0</span>', '<span class="ver">v2.0 &middot; preview</span>');
}

function injectHead(html, snippet) {
  const marker = '</head>';
  const idx = html.indexOf(marker);
  if (idx < 0) throw new Error('nao achei </head>');
  return html.slice(0, idx) + '<script>\n' + snippet + '\n</script>\n' + html.slice(idx);
}

function read(name) {
  return fs.readFileSync(path.join(utils, name), 'utf8');
}

// inicio
let inicio = markPreview(rewriteLinks(read('home.html')));
fs.writeFileSync(path.join(__dirname, 'inicio.html'), inicio, 'utf8');

// wifi
let wifi = markPreview(rewriteLinks(read('index.html')));
// o sandbox do visualizador bloqueia submit de formulario; na previa o botao chama runAttack direto
wifi = wifi.replace('<button type="submit" id="btn_attack">', '<button type="button" id="btn_attack" onClick="runAttack()">');
wifi = injectHead(wifi, wifiMock);
fs.writeFileSync(path.join(__dirname, 'wifi.html'), wifi, 'utf8');

// bluetooth
let ble = markPreview(rewriteLinks(read('ble.html')));
const oldFlag = "var IS_PREVIEW = (location.protocol === 'file:');";
if (!ble.includes(oldFlag)) throw new Error('nao achei a flag IS_PREVIEW no ble.html');
ble = ble.replace(oldFlag, 'var IS_PREVIEW = false; /* preview local com mock */');
ble = injectHead(ble, bleMock);
fs.writeFileSync(path.join(__dirname, 'bluetooth.html'), ble, 'utf8');

console.log('Previews geradas em', __dirname);
for (const f of ['inicio.html', 'wifi.html', 'bluetooth.html']) {
  console.log(' -', f, fs.statSync(path.join(__dirname, f)).size, 'bytes');
}
