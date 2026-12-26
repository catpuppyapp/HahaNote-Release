class Config {
    constructor() {
        this.language = ''
        this.editorZoom = 100
        this.previewZoom = 100
        this.wordWrap = true
        this.theme = "light"
        this.previewVisible = false
        // window
        this.width = 1280;
        this.height = 720;
        this.maximized = false;
        /**
         * {
            cursorPositions: {
              "D:/Notes/test.md": {
                anchor: 120,
                head: 120
              }
            }
         */
        this.cursorPositions = {}
    }

    // 读取配置
    load() {
        const data = localStorage.getItem('config')

        if (data) {
            try {
                Object.assign(this, JSON.parse(data))
            } catch (e) {
                console.error('read config error:', e)
            }
        }

        return this
    }

    // 保存配置
    save() {
        localStorage.setItem(
            'config',
            JSON.stringify(this)
        )
    }
}


export const configPath = {
    value: ''
}

// 全局配置实例
const config = new Config().load()

export default config
