# Wireguard - Outline Gateway
Docker-проект для схемы **WireGuard server -> tun2socks -> Shadowsocks (Outline)** в одном network namespace.
Основная цель: принимать трафик клиентов WireGuard и отправлять его в интернет через удалённый Outline сервер, без NAT на хосте.

Поругать, отблагодарить:

[![Telegram](https://img.shields.io/badge/Telegram-@endominion-blue?style=flat&logo=telegram)](https://t.me/endominion)

## Для чего это нужно и кому подойдет? 

**Keenetic** хорошо поддерживает WireGuard/OpenVPN, но нативного и простого сценария подключения к Outline/Shadowsocks `ss://` нет. 

- клиент Outline/Shadowsocks "из коробки", без доработок через OPKG/Entware/OpenWRT;
- подключение по одной `ss://` ссылке, как в приложении Outline;
- нужен Outline/Shadowsocks именно через роутер, а не через клиент на каждом устройстве;
- подойдет только тем, у кого есть на чем запускать Docker;
- выносим нагрузку от тяжелого аутлайна на отдельное устройство с дохлого роутера; 
- для роутера всё выглядит как обычный WireGuard эндпоинт, а выход в интернет идёт через удалённый Outline сервер;
- выжимаем всю скорость из соединения - у меня получилось около 500Mbps; 
![img.png](img.png)
![img_1.png](img_1.png)

## Как это работает

- `wireguard` (`linuxserver/wireguard`) поднимает `wg0` и клиентские конфиги.
- `shadowsocks` (`teddysun/shadowsocks-rust`) поднимает локальный SOCKS5 на `127.0.0.1:1080`.
- `tun2socks` (`xjasonlyu/tun2socks`) поднимает `tun0` и добавляет policy routing:
  - `ip rule add iif wg0 table 100`
  - `ip route replace default dev tun0 table 100`
- Все сервисы работают в namespace контейнера `wireguard` через `network_mode: "container:wireguard"`.

## Структура

- `compose.yaml` — запуск сервисов.
- `.env.example` — пример переменных окружения.
- `outline_config.md` — строка доступа Outline (`ss://...`).
- `scripts/gen-ss-config.sh` — генерация `ss-config/sslocal.json` из `outline_config.md`.
- `scripts/tun2socks.sh` — запуск `tun2socks` + маршрутизация для трафика с `wg0`.
- `wireguard/custom-cont-init.d/10-routing.sh` — удаление NAT-правил MASQUERADE из шаблона WireGuard.
- `wireguard/custom-cont-init.d/20-qr.sh` — печать QR-кодов peer-конфигов в логи.

## Требования

- Linux-хост с Docker Engine + Docker Compose Plugin - наш домашний сервер
- Доступ к `/dev/net/tun`
- Возможность пробросить UDP-порт WireGuard (по умолчанию `51820/udp`)

## Быстрый старт
**Важный шаг!**
1. Подготовьте env-файл:

```bash
cp .env.example .env
```

2. Проверьте значения в `.env`:

- `WG_ENDPOINT_IP` — внешний IP/домен хоста, к которому подключаются WireGuard-клиенты.
- `WG_PORT` — UDP-порт WireGuard.
- `WG_INTERNAL_SUBNET` — внутренняя подсеть WG (например, `10.10.0.0`).
- `WG_PEERS` — сколько peer-конфигов генерировать (например, `3`).
- `WG_ALLOWEDIPS` — маршруты для клиентов (по умолчанию весь трафик).

Диапазоны адресов выбираем такие, чтобы они не пересеклись с локальными или с теми, что раздает удаленный сервер Outline. 
3. Добавьте ваш Outline access key в `outline_config.md` в формате:
    
```text
ss://<base64(method:password)>@host:port/?outline=1
```
Строка, которую вам предоставит 

4. Сгенерируйте `ss-config/sslocal.json`:

```bash
./scripts/gen-ss-config.sh
```
Если забудете-при старте сгенерирует сам
5. Запустите контейнеры:

```bash
docker compose up -d
```
Первый запуск может занять несколько минут, так как Docker скачивает образы

6. Проверьте, что сервисы в статусе `healthy`/`running`:

```bash
docker compose ps
```
В некоторых случаях может некорректно определить, что контейнер `unhealthy` 
## Где взять клиентские WireGuard конфиги

После первого запуска `linuxserver/wireguard` создаёт peer-конфиги в:

- `wireguard-config/peer1/peer1.conf`
- `wireguard-config/peer2/peer2.conf`
- `wireguard-config/peer3/peer3.conf`

(Количество зависит от `WG_PEERS`.)

QR-коды выводятся в логи контейнера `wireguard` на старте.
Также они будут сохранены в файлы в виде PNG:
`wireguard-config/peer*/peer*.png` 

```bash
docker logs wireguard
```
Если файлы отсутствуют, они будет сгенерированы автоматически при старте.


## Полезные команды

```bash
# Логи всех сервисов
docker compose logs -f

# Логи только tun2socks
docker compose logs -f tun2socks

# Пересобрать sslocal.json после смены Outline ключа
./scripts/gen-ss-config.sh && docker compose restart shadowsocks

# Перезапуск всего стека
docker compose restart
```

## Диагностика
- открываем логи контейнера wireguard, ищем QR код в консоли, добавляем на телефоне который подключен к вашему 
WiFi новое соединение WG. Генерируются по  умолчанию три кода - запомните какой использован. На роутер лучше загрузить другой.
Если сайты открываются, то остальные пункты нам не нужны.
- `outline_config.md is empty or invalid`:
  - Проверьте, что в файле одна валидная строка `ss://...`.
- `failed to parse outline_config.md`:
  - Проверьте формат `ss://base64@host:port`.
- `wg0 not found after 60s`:
  - WireGuard не поднялся, проверьте `docker compose logs wireguard`.
- Нет интернета через VPN:
  - Проверьте доступность Outline сервера и корректность `ss-config/sslocal.json`.

## Доработки и улучшения
Планируются улучшения по мере появления новых сценариев и обратной связи.

## Лицензия
Проект распространяется "как есть". Использование — на ваш риск и усмотрение.

