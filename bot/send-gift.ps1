# ============================================================
#  Одноразовая отправка подарка через Telegram-бота.
#  Как получить токен: Telegram -> @BotFather -> /newbot
#  Важно: бот не может написать первым. Пусть Вика сначала
#  откроет ссылку бота (https://t.me/ИМЯ_БОТА) и нажмёт Start.
# ============================================================

param(
    [string]$Token = $env:TG_BOT_TOKEN,
    [string]$ChatId = $env:TG_CHAT_ID,
    [string]$MessageFile = (Join-Path $PSScriptRoot 'gift-message.json')
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (-not $Token) {
    Write-Host ''
    Write-Host 'Вставь токен бота от @BotFather (выглядит как 123456789:AA...):' -ForegroundColor Yellow
    $Token = Read-Host 'Token'
}
$Token = $Token.Trim()
$api = "https://api.telegram.org/bot$Token"

if (-not (Test-Path $MessageFile)) {
    throw "Не найден файл сообщения: $MessageFile"
}
$gift = Get-Content -Raw -Encoding UTF8 $MessageFile | ConvertFrom-Json

# Проверяем, что токен рабочий
try {
    $me = Invoke-RestMethod -Uri "$api/getMe" -TimeoutSec 30
    Write-Host ("Бот: @{0} ({1})" -f $me.result.username, $me.result.first_name) -ForegroundColor Cyan
} catch {
    throw "Не получилось подключиться к боту. Проверь токен. Ошибка: $($_.Exception.Message)"
}

# Если chat_id не задан — берём последний личный чат из обновлений
if (-not $ChatId) {
    Write-Host 'Ищу чат... (если пусто — пусть Вика нажмёт Start боту и запусти скрипт снова)' -ForegroundColor Yellow
    $updates = Invoke-RestMethod -Uri "$api/getUpdates?timeout=30" -TimeoutSec 40
    $chats = @(
        $updates.result |
            ForEach-Object { $_.message.chat } |
            Where-Object { $_ -and $_.type -eq 'private' } |
            Sort-Object id -Unique
    )
    if ($chats.Count -eq 0) {
        throw 'Пока нет ни одного сообщения боту. Открой ссылку бота, нажми Start (или попроси Вику), затем запусти скрипт ещё раз.'
    }
    $chat = $chats[-1]
    $ChatId = [string]$chat.id
    Write-Host ("Чат найден: {0} (id {1})" -f $chat.first_name, $ChatId) -ForegroundColor Green
}

# Собираем тело запроса: шаблон сообщения + chat_id
$payload = [ordered]@{
    chat_id                  = $ChatId
    text                     = $gift.text
    parse_mode               = $gift.parse_mode
    disable_web_page_preview = $gift.disable_web_page_preview
    reply_markup             = $gift.reply_markup
}
$json = $payload | ConvertTo-Json -Depth 12
$bytes = [System.Text.Encoding]::UTF8.GetBytes($json)

$res = Invoke-RestMethod -Uri "$api/sendMessage" -Method Post `
    -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 30

if ($res.ok) {
    Write-Host ''
    Write-Host 'ГОТОВО! Бот отправил Вике сообщение с кнопкой «Твой подарок».' -ForegroundColor Green
} else {
    Write-Host 'Telegram вернул ошибку:' -ForegroundColor Red
    $res | ConvertTo-Json -Depth 8
}
