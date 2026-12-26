import { readTextFile, writeTextFile, mkdir } from '@tauri-apps/plugin-fs'
import { dirname } from '@tauri-apps/api/path'


const maxPosRecordCount = 50;

function isObject(value) {
    return value !== null &&
        typeof value === 'object' &&
        !Array.isArray(value);
}


class Config {
    constructor() {
        this.language = ''
        this.editorZoom = 100
        this.previewZoom = 100
        this.wordWrap = true
        this.theme = "light"
        this.previewVisible = false

        // window
        this.width = 1280
        this.height = 720
        this.maximized = false

        /**
         * {
            cursorPositions: {
                "D:/Notes/test.md": {
                    // 使用这两个恢复光标位置，
                    anchor: 120,
                    head: 120,
                    // 可能是滚动位置
                    scrollTop: view.scrollDOM.scrollTop,
                    scrollLeft: view.scrollDOM.scrollLeft,
                    // 记录创建的时间，用来在超过限制的条目数量时，删除旧条目
                    timestamp: Date.now()
                }
            }
        */
        this.cursorPositions = {}
    }

    // 读取配置文件
    async load() {
        try {
            const text = await readTextFile(configPath.value)
            const data = JSON.parse(text)

            Object.assign(this, data)

            await this.removeCursorItemsIfOverflow();
        } catch (e) {
            console.error('Read config error:', e)
        }

        return this
    }

    // 如果保存的光标记录数超过限制数量，移除，然后保存到配置文件
    async removeCursorItemsIfOverflow() {
        const entries = Object.entries(this.cursorPositions)
        if (entries.length > maxPosRecordCount) {
            entries.sort((a, b) => (a[1].timestamp || 0) - (b[1].timestamp || 0))

            const deleteCount = entries.length - maxPosRecordCount
            let deletedCnt = 0;
            for (let i = 0; i < deleteCount; i++) {
                const path = entries[i][0];
                // 不移除当前编辑的文件的位置信息
                if (path != currentOpenedFilePath.value) {
                    deletedCnt++;
                    delete this.cursorPositions[path]
                }
            }

            // force write to file
            if(deletedCnt > 0) {
                await this.writeToFile();
            }
        }
    }

    // 递归合并配置
    // 若值同时存在于内存和硬盘文件，使用内存中的值，若仅存在于一方，保留到result中
    // 若是数组，会直接用内存中的值覆盖硬盘文件中的值
    merge(disk, memory) {
        const result = { ...disk }

        for (const key of Object.keys(memory)) {
            const memoryValue = memory[key]
            const diskValue = disk[key]

            if (
                isObject(memoryValue) &&
                isObject(diskValue)
            ) {
                result[key] = this.merge(diskValue, memoryValue)
            } else {
                result[key] = memoryValue
            }
        }

        return result
    }

    // 保存配置
    async save() {
        let diskData = {}

        try {
            const text = await readTextFile(configPath.value)
            diskData = JSON.parse(text)
        } catch (e) {
            console.error('Read config before save error:', e)
        }

        const mergedData = this.merge(diskData, this)

        Object.assign(this, mergedData)

        await this.writeToFile();
    }

    async writeToFile() {
        await mkdir(await dirname(configPath.value), { recursive: true })
        await writeTextFile(configPath.value, JSON.stringify(this))
    }
}

export const configPath = {
    value: ''
}

export const currentOpenedFilePath = {
    value: ''
}

// 全局配置实例
const config = new Config()

export default config
