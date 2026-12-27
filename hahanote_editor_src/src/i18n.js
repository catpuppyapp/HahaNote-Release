import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'

import zhCN from './locales/zh-CN/translation.json'
import enUS from './locales/en-US/translation.json'
import config from './config/config.js'


// supported language
const supportedLanguages = {
    'zh-CN': {
        translation: zhCN,
        langKey: "langChinese"
    },
    'en-US': {
        translation: enUS,
        langKey: "langEnglish"
    }
}

export const supportedLanguagesAndAuto = {
    '': {
        langKey: "auto"
    },
    ...supportedLanguages
}

// 判断支持的语言
export function detectLanguage() {
    // if is supported language, use it
    const sysLang = navigator.language
    if (supportedLanguages[sysLang]) {
        return sysLang;
    }

    // else use english
    return 'en-US'
}

function getLanguageFromConfig() {
    if (supportedLanguages[config.language]) {
        return config.language;
    }

    return ''
}

// should call this after config loaded
export async function initLanguage() {
    await i18n.use(initReactI18next).init({
        resources: supportedLanguages,

        lng: getLanguageFromConfig() || detectLanguage(),

        fallbackLng: 'en-US',

        interpolation: {
            // gpt said: 为true时，转义html标签防止xss，就是会把语言文件中的<>之类的字符转义，避免当作html解析。
            // 因为 React 已经负责普通 JSX 文本的转义，所以这里不需要再次转义。
            // 但如果把翻译结果直接作为 HTML 插入 DOM，仍然需要处理。
            // 未测试gpt说的是否正确
            escapeValue: false
        }
    })
}


export default i18n
