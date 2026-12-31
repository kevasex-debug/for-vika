# ============================================================
#  Постоянный бот «Твой подарок».
#  Каждому, кто напишет /start (или любое сообщение) в личку,
#  отправляет сообщение с кнопкой «Твой подарок 🎁».
#
#  Запуск:  run-bot.bat  (или с TG_BOT_TOKEN в окружении).
#  Работает, пока открыто это окно / включён компьютер.
#  Для круглосуточной работы без компьютера — worker.js (Cloudflare).
# ============================================================

param(
    [string]$Token = $env:TG_BOT_TOKEN,
    [string]$MessageFile = (Join-Path $PSScriptRoot 'gift-message.json'),
    [int]$Minutes = 720
)

$ErrorActionPreference = 'Continue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if (-not $Token) {
    Write-Host 'Вставь токен бота от @BotFather:' -ForegroundColor Yellow
    $Token = Read-Host 'Token'
}
$Token = $Token.Trim()
$api = "https://api.telegram.org/bot$Token"

$gift = Get-Content -Raw -Encoding UTF8 $MessageFile | ConvertFrom-Json

$me = Invoke-RestMethod -Uri "$api/getMe" -TimeoutSec 30
Write-Host ("Бот @{0} запущен. Отвечаю каждому на /start. Окно: {1} мин. (Ctrl+C — стоп)" -f $me.result.username, $Minutes) -ForegroundColor Cyan

# Пропускаем старые (уже обработанные) апдейты, чтобы не слать дубли
$offset = 0
try {
    $backlog = Invoke-RestMethod -Uri "$api/getUpdates?timeout=0&limit=100" -TimeoutSec 15
    if ($backlog.result.Count -gt 0) {
        $offset = ($backlog.result | ForEach-Object { $_.update_id } | Measure-Object -Maximum).Maximum + 1
        Write-Host ("Пропущено старых обновлений: {0}, offset={1}" -f $backlog.result.Count, $offset) -ForegroundColor DarkGray
    }
} catch {
    Write-Host ("Не удалось прочитать бэклог: {0}" -f $_.Exception.Message) -ForegroundColor DarkYellow
}

# Чаты, которым уже отправили подарок по обычному сообщению (не /start)
$sentOnce = New-Object 'System.Collections.Generic.HashSet[string]'
$deadline = (Get-Date).AddMinutes($Minutes)

function Send-Gift {
    param([string]$ChatId)
    $payload = [ordered]@{
        chat_id                  = $ChatId
        text                     = $gift.text
        parse_mode               = $gift.parse_mode
        disable_web_page_preview = $gift.disable_web_page_preview
        reply_markup             = $gift.reply_markup
    }
    $json = $payload | ConvertTo-Json -Depth 12
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    return Invoke-RestMethod -Uri "$api/sendMessage" -Method Post `
        -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 30
}

while ((Get-Date) -lt $deadline) {
    try {
        $updates = Invoke-RestMethod -Uri "$api/getUpdates?offset=$offset&timeout=25&allowed_updates=%5B%22message%22%5D" -TimeoutSec 35
        foreach ($u in $updates.result) {
            $offset = $u.update_id + 1
            $chat = $u.message.chat
            if (-not $chat -or $chat.type -ne 'private') { continue }

            $cid = [string]$chat.id
            $text = [string]$u.message.text
            $isStart = $text -match '^/start'

            # /start — всегда с подарком; прочий текст — один раз на чат
            if (-not $isStart -and $sentOnce.Contains($cid)) {
                Write-Host ("[{0}] {1}: повторное сообщение без /start — игнор" -f (Get-Date -Format 'HH:mm:ss'), $cid) -ForegroundColor DarkGray
                continue
            }

            $res = Send-Gift -ChatId $cid
            if ($res.ok) {
                [void]$sentOnce.Add($cid)
                Write-Host ("[{0}] ПОДАРОК -> {1} ({2}) {3}" -f (Get-Date -Format 'HH:mm:ss'), $cid, $chat.first_name, $(if ($isStart) { '/start' } else { 'msg' })) -ForegroundColor Green
            } else {
                Write-Host ("Ошибка отправки в {0}: {1}" -f $cid, ($res | ConvertTo-Json -Depth 5)) -ForegroundColor Red
            }
        }
    } catch {
        Write-Host ("Сеть/Telegram: {0}" -f $_.Exception.Message) -ForegroundColor DarkYellow
        Start-Sleep -Seconds 3
    }
}

Write-Host 'Окно работы бота истекло. Запусти run-bot.bat снова для продолжения.' -ForegroundColor Yellow
