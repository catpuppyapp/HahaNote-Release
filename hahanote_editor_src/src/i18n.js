import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'

import zhCN from './locales/zh-CN/translation.json'
import enUS from './locales/en-US/translation.json'
import config from './config/config.js'


const resources = {
    'zh-CN': {
        translation: zhCN
    },
    'en-US': {
        translation: enUS
    }
}

// 获取系统语言
const systemLanguage = navigator.language

// 判断支持的语言
function getLanguage() {
    if (systemLanguage.startsWith('zh')) {
        return 'zh-CN'
    }

    return 'en-US'
}

const savedLanguage = config.language

i18n.use(initReactI18next).init({
    resources,

    lng: savedLanguage || getLanguage(),

    fallbackLng: 'en-US',

    interpolation: {
        escapeValue: false
    }
})

export default i18n
