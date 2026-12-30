# DuckDNS Updater for Windows

Маленький скрипт для Windows, который держит ваш домен `*.duckdns.org` привязанным к текущему внешнему IP компьютера. Он работает за роутером, за NAT и за VPN (в последнем случае в DuckDNS попадёт IP выхода VPN).

- Каждые 5 минут (и через минуту после входа в Windows) скрипт отправляет запрос в DuckDNS, окно не мелькает.
- Токен хранится зашифрованным через Windows DPAPI: расшифровать его может только ваш пользователь на этом компьютере. В открытом виде токен нигде не лежит и в репозиторий не попадает.
- В лог пишутся только смены IP и ошибки.
- Права администратора не нужны.

## Установка

1. Зарегистрируйтесь на [duckdns.org](https://www.duckdns.org), создайте домен (например, `myhome`) и скопируйте свой token со страницы.
2. Скачайте репозиторий (**Code → Download ZIP**) и распакуйте его, или выполните `git clone`.
3. Откройте PowerShell в этой папке и выполните:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Domain myhome
```

4. Вставьте токен, когда скрипт попросит (ввод скрытый). В конце увидите `OK: myhome -> <ваш IP>`.

Несколько доменов и другой интервал:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Domain myhome,myoffice -IntervalMinutes 10
```

Чтобы сменить домен или токен, просто запустите `install.ps1` ещё раз.

## Где что лежит

`%LOCALAPPDATA%\DuckDnsUpdater`:

| Файл | Что это |
|---|---|
| `update.ps1` | сам скрипт обновления |
| `run-hidden.vbs` | запуск без окна |
| `config.json` | список доменов |
| `token.dpapi` | токен, зашифрованный DPAPI |
| `duckdns.log` | лог смен IP и ошибок |
| `last_ip.txt` | последний отправленный IP |

Задача в Планировщике заданий называется **DuckDNS Updater**.

## Проверка

```powershell
Get-Content $env:LOCALAPPDATA\DuckDnsUpdater\duckdns.log
Resolve-DnsName myhome.duckdns.org
```

## Удаление

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

## Ограничения

- Задача работает, пока пользователь вошёл в Windows (если нужен запуск без входа, включите автологин или переделайте задачу на «выполнять для всех пользователей»).
- Обновляется только IPv4.
