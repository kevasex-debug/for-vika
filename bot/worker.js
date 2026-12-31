/* ============================================================
   Вариант постоянного бота в облаке (Cloudflare Worker).
   Бесплатно, не нужен включённый компьютер.

   1. Зарегистрируйся на https://dash.cloudflare.com -> Workers & Pages
   2. Create -> Create Worker -> вставь этот код -> Deploy
   3. В настройках воркера (Settings -> Variables) добавь
      переменную BOT_TOKEN — токен от @BotFather (Encrypt).
   4. Зарегистрируй вебхук, открыв в браузере ссылку:
      https://api.telegram.org/bot<ТВОЙ_ТОКЕН>/setWebhook?url=https://<АДРЕС_ВОРОКЕРА>.workers.dev
   5. Готово: каждый, кто напишет боту /start, получит кнопку.
   ============================================================ */

const SITE_URL = 'https://kevasex-debug.github.io/for-vika/';

const GIFT = {
  text: 'Вика, это для тебя 🌹\n\nНажми на кнопку — внутри роза, собранная из слов для тебя. И кое-что ещё...',
  parse_mode: 'HTML',
  disable_web_page_preview: true,
  reply_markup: {
    inline_keyboard: [[
      { text: 'Твой подарок 🎁', url: SITE_URL }
    ]]
  }
};

async function sendGift(token, chatId) {
  await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ chat_id: chatId, ...GIFT })
  });
}

export default {
  async fetch(request, env) {
    if (request.method !== 'POST') {
      return new Response('gift bot is running', { status: 200 });
    }
    try {
      const update = await request.json();
      const chatId = update?.message?.chat?.id;
      if (chatId && env.BOT_TOKEN) {
        await sendGift(env.BOT_TOKEN, chatId);
      }
    } catch (err) {
      // Telegram повторяет доставку только на 5xx; на ошибки ответа не падаем
      return new Response('ok', { status: 200 });
    }
    return new Response('ok', { status: 200 });
  }
};
