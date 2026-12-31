# ============================================================
#  Постоянный бот: на любое сообщение (в т.ч. /start)
#  отправляет Вике кнопку «Твой подарок».
#  Работает, пока открыто это окно. Для разовой отправки
#  достаточно send-gift.ps1 (или send-gift.bat).
# ============================================================

param(
    [string]$Token = $env:TG_BOT_TOKEN,
    [string]$MessageFile = (Join-Path $PSScriptRoot 'gift-message.json')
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
Write-Host ("Бот @{0} запущен. Жду сообщения... (Ctrl+C — остановить)" -f $me.result.username) -ForegroundColor Cyan

$offset = 0
while ($true) {
    try {
        $updates = Invoke-RestMethod -Uri "$api/getUpdates?offset=$offset&timeout=25&allowed_updates=%5B%22message%22%5D" -TimeoutSec 35
        foreach ($u in $updates.result) {
            $offset = $u.update_id + 1
            $chat = $u.message.chat
            if (-not $chat) { continue }

            $payload = [ordered]@{
                chat_id                  = $chat.id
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
                Write-Host ("[{0}] Подарок отправлен в чат {1} ({2})" -f (Get-Date -Format 'HH:mm:ss'), $chat.id, $chat.first_name) -ForegroundColor Green
            } else {
                Write-Host ("Ошибка отправки в чат {0}" -f $chat.id) -ForegroundColor Red
            }
        }
    } catch {
        Write-Host ("Сеть/Telegram: {0}" -f $_.Exception.Message) -ForegroundColor DarkYellow
        Start-Sleep -Seconds 3
    }
}
