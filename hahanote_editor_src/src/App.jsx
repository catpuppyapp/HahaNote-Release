import hljs from "highlight.js";
import { syntaxHighlighting, defaultHighlightStyle } from "@codemirror/language";
import { useEffect, useRef, useState } from "react";
import { EditorView, basicSetup } from "codemirror";
import { Compartment, EditorSelection, Prec } from "@codemirror/state";
import { markdown } from "@codemirror/lang-markdown";
import { undo, redo, undoDepth, redoDepth, indentWithTab } from "@codemirror/commands";
import { marked } from "marked";
import DOMPurify from "dompurify";
import { readTextFile, writeTextFile } from "@tauri-apps/plugin-fs";
import "./App.css";
import { useTranslation } from 'react-i18next';
import config, { configPath, currentOpenedFilePath } from './config/config.js';
import { Undo2, Redo2, Save, WrapText, Languages, Moon, Sun, Eye, EyeOff, RefreshCw } from 'lucide-react';
import { invoke } from '@tauri-apps/api/core';
import { getCurrentWindow } from "@tauri-apps/api/window";
import { stat } from "@tauri-apps/plugin-fs";
import { oneDark } from "@codemirror/theme-one-dark";
import { open } from "@tauri-apps/plugin-shell";
import { dirname, resolve } from "@tauri-apps/api/path";
import { convertFileSrc } from "@tauri-apps/api/core";
import { supportedLanguagesAndAuto, detectLanguage } from "./i18n.js";
import { getName } from '@tauri-apps/api/app'
import { keymap } from '@codemirror/view';
import { initAfterConfigReady } from './util/initUtil.js'


const args = await invoke('get_launch_args')
const filePath = await resolve(args.file);

// 设这个主要是为了给config.js用的，方便它访问当前编辑的文件
currentOpenedFilePath.value = filePath;

const argConfigPath = args.config;
configPath.value = await resolve(argConfigPath);

console.log("filePath:", filePath)
console.log("configPath:", configPath.value)

await config.load();
await initAfterConfigReady();

const filePathArr = filePath.split(/[\\/]/);
const filename = filePathArr[filePathArr.length - 1];
const fileParentName = filePathArr[filePathArr.length - 2];
//设置窗口标题
// e.g. abc.txt (parentDirName) - AppName
await getCurrentWindow().setTitle(`${filename} (${fileParentName}) - ${await getName()}`);


const shortcutKeyPreviewVisible = "Ctrl+Alt+P"

marked.setOptions({
  breaks: true,
  gfm: true,
  // 用highlight.js，所以不用设这个，ai说的，我没测
  highlight: undefined,
});

const renderer = new marked.Renderer();

renderer.code = ({ text, lang }) => {
  let highlighted;

  if (lang && hljs.getLanguage(lang)) {
    highlighted = hljs.highlight(text, {
      language: lang,
    }).value;
  } else {
    highlighted = hljs.highlightAuto(text).value;
  }

  return `
    <pre>
      <code class="hljs language-${lang || ""}">
        ${highlighted}
      </code>
    </pre>
  `;
};

marked.use({ renderer });


const lineWrapping = new Compartment();
const editorTheme = new Compartment();

const btnSize = 18;

export default function App() {
  // 这样的问题在于，如果在函数中使用默认的t，
  // 切换语言后必须重启才能拿到最新的语言，所以一律使用i18n.t即可
  // const { t, i18n } = useTranslation();
  const { _, i18n } = useTranslation();
  const [editorZoom, setEditorZoom] = useState(config.editorZoom ?? 100);
  const [previewZoom, setPreviewZoom] = useState(config.previewZoom ?? 100);
  const [showLanguageMenu, setShowLanguageMenu] = useState(false);
  const [theme, setTheme] = useState(config.theme ?? "light");

  const editorRef = useRef(null);
  const viewRef = useRef(null);
  const contentRef = useRef("");
  const previewRef = useRef(null);
  const contentLoaded = useRef(false);
  const fileInfoRef = useRef(null);
  const configSaveTimer = useRef(null);
  const isDialogVisible = useRef(false);
  const isInited = useRef(false);

  const [content, setContent] = useState("");
  const [wordWrap, setWordWrap] = useState(config.wordWrap ?? true);
  const [previewVisible, setPreviewVisible] = useState(config.previewVisible ?? true);
  const [html, setHtml] = useState("");
  const [charCount, setCharCount] = useState(0);
  const [selectedCharCount, setSelectedCharCount] = useState(0);

  // 若不用ref，闭包会捕获值，导致检测不到最新值
  const [dirty, setDirtyState] = useState(false);
  const dirtyRef = useRef(dirty);
  function setDirty(value) {
    dirtyRef.current = value;
    setDirtyState(value);
  }



  const closeDialogTimer = useRef(null)
  // 弹窗会导致焦点丢失，触发自动保存，但应用内弹窗不应触发，所以设此函数
  async function showDialog(act) {
    // clear null也无bug，不需判断
    clearTimeout(closeDialogTimer.current);

    isDialogVisible.current = true;

    const result = await act();

    closeDialogTimer.current = setTimeout(() => {
      isDialogVisible.current = false;

      // 这行其实不需要，即使不设null，反复clear也无bug
      // closeDialogTimer.current = null;
    }, 1000);

    return result;
  }


  const [lineBreak, setLineBreakState] = useState("LF");
  const [showLineBreakMenu, setShowLineBreakMenu] = useState(false);
  const lineBreakRef = useRef(lineBreak);
  
  function setLineBreak(value) {
    lineBreakRef.current = value;
    setLineBreakState(value);
  }

  function detectLineBreak(text) {
    const match = text.match(/\r\n|\n|\r/);
    // 除非精确匹配到\r\n，否则默认lf
    return match?.[0] === "\r\n" ? "CRLF" : "LF";
  }

  function changeLineBreak(value) {
    if (value === lineBreak) {
      setShowLineBreakMenu(false);
      return;
    }

    setLineBreak(value);
    setDirty(true);
    setShowLineBreakMenu(false);
  }

  async function changeTheme(value) {
    setTheme(value);
    await getCurrentWindow().setTheme(value);
    document.documentElement.setAttribute("app-theme", value);
    config.theme = value
    await config.save();
  }

  const changeLanguage = async (lang) => {
    await i18n.changeLanguage(lang || detectLanguage());

    // 空字符串代表自动切换语言，空字符串为假，
    // 但undefined也为假，
    // 所以避免存入undefined之类的值，
    // 做下判断
    config.language = lang ? lang : "";
    await config.save();
  };


  useEffect(() => {
    getCurrentWindow().setTheme(theme);
    document.documentElement.setAttribute("app-theme", theme);
  }, []);


  useEffect(() => {
    let unlisten;
    let cancelled = false;
    let timer;
    const win = getCurrentWindow();

    win.onResized(async ({ payload }) => {
      clearTimeout(timer);

      timer = setTimeout(async () => {
        config.maximized = await win.isMaximized();

        // 非最大化时才保存窗口尺寸
        if (!config.maximized) {
          const scaleFactor = await win.scaleFactor();
          const size = payload.toLogical(scaleFactor);
          config.width = size.width;
          config.height = size.height;
        }

        await config.save();

        console.log("window size saved");
      }, 500);
    }).then((fn) => {
      if (cancelled) {
        fn();
      } else {
        unlisten = fn;
      }
    });

    return () => {
      cancelled = true;
      clearTimeout(timer);
      unlisten?.();
    };
  }, []);


  // 关闭窗口时保存文件
  useEffect(() => {
    let unlisten;
    let cancelled = false;
    let readyToColse = false;

    getCurrentWindow().onCloseRequested(async (event) => {
      if(readyToColse) {
        return;
      }

      // 阻止关闭弹窗
      event.preventDefault();

      // dirty则save内容并保存光标位置；否则仅保存光标位置
      if (dirtyRef.current) {
        // dirty, needs save
        try {
          await saveFile();
        } catch (error) {
          console.error("Failed to save file when closing window:", error);
        }
      }else {
        // not changed, only save cursor position
        await savePos();
      }

      // 执行操作后，可以关闭弹窗了
      readyToColse = true;

      // call close again
      await getCurrentWindow().close();
    }).then((fn) => {
      if (cancelled) {
        fn();
      } else {
        unlisten = fn;
      }
    });

    return () => {
      cancelled = true;
      unlisten?.();
    };
  }, []);

  useEffect(() => {
    const view = viewRef.current;
    if (!view) return;

    view.dispatch({
      effects: editorTheme.reconfigure(
        theme === "dark"
          ? oneDark
          : syntaxHighlighting(defaultHighlightStyle)
      )
    });
  }, [theme]);

  // 初始化编辑器
  useEffect(() => {
    let view;
    let cancelled = false;

    const initEditor = async () => {
      try {
        await loadFile();

        if (cancelled) return;

        view = new EditorView({
          doc: contentRef.current,
          extensions: [
            basicSetup,
            markdown(),
            lineWrapping.of(EditorView.lineWrapping),
            // Prec的作用是提高快捷键的优先级，
            // 不然按ctrl+g会触发默认的搜索框而不是期望的跳转行
            Prec.highest(keymap.of([
              {
                key: 'Mod-g',
                run: (view) => {
                  goToLine(view);
                  return true;
                }
              },
              indentWithTab,
            ])),
            editorTheme.of(
              theme === "dark"
                ? oneDark
                : syntaxHighlighting(defaultHighlightStyle)
            ),
            EditorView.updateListener.of((update) => {
              if (!contentLoaded.current) {
                return;
              }

              if (update.docChanged) {
                const text = update.state.doc.toString();

                contentRef.current = text;
                setContent(text);
                setDirty(true);

                setCharCount(text.length);
              }

              const selection = update.state.selection.main;
              setSelectedCharCount(selection.to - selection.from);
            }),
          ],
          parent: editorRef.current,
        });

        viewRef.current = view;


        // focus editor on first time loaded file
        // requestAnimationFrame() 的作用是：
        // 请求浏览器在下一次屏幕绘制之前执行指定的函数，
        // 不保证 DOM 已经完成绘制，只是安排在下一次绘制之前执行。
        if (!isInited.current) {
          isInited.current = true;

          // 初次加载内容时，view还没创建，
          // 所以需要在创建editor view后恢复上次编辑位置
          restorePos();
        }
      } catch (error) {
        console.error("Failed to initialize editor:", error);
      }
    };

    initEditor();

    return () => {
      cancelled = true;
      contentLoaded.current = false;

      view?.destroy();
      viewRef.current = null;
    };
  }, []);

  useEffect(() => {
    const id = "highlight-theme";
    let link = document.getElementById(id);

    if (!link) {
      link = document.createElement("link");
      link.id = id;
      link.rel = "stylesheet";
      document.head.appendChild(link);
    }

    link.href = theme === "dark"
      ? "/highlight/github-dark.css"
      : "/highlight/github.css";
  }, [theme]);

  useEffect(() => {
    let unlisten;
    let cancelled = false;

    getCurrentWindow().onFocusChanged(async ({ payload: focused }) => {
      if (isDialogVisible.current) {
        return;
      }

      try {
        if (focused) { // focused, check reload if needed
          console.log("regain focus: will reload file if file on disk is modified")
          reloadFileIfChanged();
        }else {  //lost focus, save if dirty
          console.log("lost focus: will save file if editor content is dirty")
          saveFile();
        }
      } catch (error) {
        console.error("Failed to check need reload file or not:", error);
      }
    }).then((fn) => {
      if (cancelled) {
        fn();
      } else {
        unlisten = fn;
      }
    });

    return () => {
      cancelled = true;
      unlisten?.();
    };
  }, []);

  useEffect(() => {
    return () => {
      clearTimeout(configSaveTimer.current);
    };
  }, []);

  async function reloadFileIfChanged() {
    const info = await stat(filePath);

    const currentInfo = {
      mtime: info.mtime?.getTime(),
      size: info.size,
    };

    const previousInfo = fileInfoRef.current;

    if (
      previousInfo &&
      (
        currentInfo.mtime !== previousInfo.mtime ||
        currentInfo.size !== previousInfo.size
      )
    ) {
      await loadFile();
    }
  }

  async function loadFile() {
    if (!filePath) return;

    contentLoaded.current = false;
    try {
      // 若当前实例非空，先保存光标位置，加载文件后再恢复
      if(viewRef.current) {
        await savePos();
      }

      const text = await readTextFile(filePath);
      setLineBreak(detectLineBreak(text));

      setEditorContent(text);
      restorePos();

      await updateFileInfoRef();

      setCharCount(text.length);

      contentLoaded.current = true;
    } catch (error) {
      console.error("Failed to load file:", error);
    }

    console.log("file loaded")
  }

  async function updateFileInfoRef() {
    const info = await stat(filePath);
    fileInfoRef.current = {
      mtime: info.mtime?.getTime() ?? 0,
      size: info.size,
    };
  }



  useEffect(() => {
    const element = previewRef.current;
    if (!element) return;

    const handleWheel = (e) => {
      if (e.ctrlKey) {
        e.preventDefault();
        handleZoom("preview", e.deltaY);
      }
    };

    element.addEventListener("wheel", handleWheel, { passive: false });

    return () => {
      element.removeEventListener("wheel", handleWheel);
    };
  }, [previewZoom]);


  useEffect(() => {
    const element = editorRef.current;
    if (!element) return;

    const handleWheel = (e) => {
      if (e.ctrlKey) {
        e.preventDefault();
        handleZoom("editor", e.deltaY);
      }
    };

    element.addEventListener("wheel", handleWheel, { passive: false });

    return () => {
      element.removeEventListener("wheel", handleWheel);
    };
  }, [editorZoom]);


  // 快捷键
  useEffect(() => {
    function handleKeyDown(e) {
      const key = e.key.toLowerCase();

      // pressed f5 and not with any modifier keys
      if(key == "f5" && !(e.ctrlKey || e.metaKey || e.shiftKey || e.altKey)) {
        e.preventDefault();
        reloadFile();
        return;
      }

      // ctrl+some key
      
      if (!(e.ctrlKey || e.metaKey)) return;

      if (key === "s") {
        // ctrl+s
        e.preventDefault();
        saveFile();
      } else if (key === "z" && !e.shiftKey) { 
        // ctrl+z
        e.preventDefault();

        if (viewRef.current) {
          doUndo();
        }
      } else if (key === "y" || (e.shiftKey && key === "z")) {
        // ctrl+y or ctrl+shift+z
        e.preventDefault();

        if (viewRef.current) {
          doRedo();
        }
      } else if (key === "p" && e.altKey) {
        // ctrl+alt+p, preview md
        e.preventDefault();

        togglePreview();
      }
    }

    window.addEventListener("keydown", handleKeyDown);

    return () => {
      window.removeEventListener("keydown", handleKeyDown);
    };
  }, [dirty, previewVisible]);

  // 预览 HTML 安全过滤
  // 仅在预览打开时转换 Markdown
  useEffect(() => {
    if (!previewVisible) return;

    let cancelled = false;

    async function renderMarkdown() {
      const view = viewRef.current;

      const latestContent = view
        ? view.state.doc.toString()
        : contentRef.current;

      const result = DOMPurify.sanitize(
        marked.parse(latestContent)
      );

      const parser = new DOMParser();
      const doc = parser.parseFromString(result, "text/html");

      if (filePath) {
        const baseDir = await dirname(filePath);

        const images = Array.from(doc.querySelectorAll("img"));

        await Promise.all(
          images.map(async (img) => {
            const src = img.getAttribute("src");

            if (
              !src ||
              /^(https?:|data:|blob:|file:)/i.test(src) ||
              src.startsWith("//") ||
              src.startsWith("#")
            ) {
              return;
            }

            const imagePath = await resolve(baseDir, src);

            // 保存本地原始路径，供点击图片时调用系统程序
            img.dataset.localPath = imagePath;

            // 转换成 Tauri Asset Protocol URL，用于 WebView 显示图片
            const normalizedPath = imagePath.replace(/\\/g, "/");
            img.src = convertFileSrc(normalizedPath);
          })
        );
      }

      if (!cancelled) {
        setHtml(doc.body.innerHTML);
      }
    }

    renderMarkdown().catch((error) => {
      console.error("Failed to render Markdown:", error);
    });

    return () => {
      cancelled = true;
    };
  }, [content, previewVisible]);


  function restorePos() {
    const path = filePath;
    const view = viewRef.current;
    if (!view || !path) return;

    const position = config.cursorPositions[path];
    if (!position) {
      view.focus();
      return;
    }

    // console.log("cursor position:", position)

    const max = view.state.doc.length;
    const anchor = Math.min(position.anchor, max);
    const head = Math.min(position.head, max);

    view.dispatch({
      selection: EditorSelection.range(anchor, head)
    });

    requestAnimationFrame(() => {
      view.scrollDOM.scrollTop = position.scrollTop ?? 0;
      view.scrollDOM.scrollLeft = position.scrollLeft ?? 0;
      view.focus();
    });
  }

  // if saveConfig true, will write to disk, else only save to config in memory
  // 注：默认参数传入时会解构覆盖默认值，传空对象，即解构空对象然后和默认值合并，最终就会使用默认值
  async function savePos({saveConfig = true} = {}) {
    const view = viewRef.current;
    if (!view || !filePath) return;

    const selection = view.state.selection.main;

    config.cursorPositions[filePath] = {
      anchor: selection.anchor,
      head: selection.head,
      scrollTop: view.scrollDOM.scrollTop,
      scrollLeft: view.scrollDOM.scrollLeft,
      timestamp: Date.now()
    };

    if(saveConfig) {
      await config.save();
    }
  }

  function handleZoom(type, delta) {
    const setter = type === "editor" ? setEditorZoom : setPreviewZoom;
    const key = type === "editor" ? "editorZoom" : "previewZoom";
    const current = type === "editor" ? editorZoom : previewZoom;

    const next = Math.min(200, Math.max(50, current + (delta < 0 ? 5 : -5)));

    if (next === current) return;

    setter(next);
    config[key] = next;

    clearTimeout(configSaveTimer.current);

    configSaveTimer.current = setTimeout(() => {
      config.save();
      configSaveTimer.current = null;
    }, 1000);
  }

  function toggleLineWrapping(enabled) {
    viewRef.current.dispatch({
      effects: lineWrapping.reconfigure(
        enabled ? EditorView.lineWrapping : []
      )
    });
  }

  // 更新编辑器内容
  function setEditorContent(text) {
    contentRef.current = text;
    setContent(text);

    const view = viewRef.current;

    if (view) {
      view.dispatch({
        changes: {
          from: 0,
          to: view.state.doc.length,
          insert: text,
        },
      });
    }

    setDirty(false);
  }

  // 保存文件
  async function saveFile(force = false) {
    if(!force && !dirtyRef.current) {
      return;
    }

    const separator = lineBreakRef.current === "CRLF" ? "\r\n" : "\n";
    const text = contentRef.current.replace(/\r\n|\r|\n/g, separator);
    await writeTextFile(filePath, text);
    await updateFileInfoRef();
    await savePos(filePath);
    setDirty(false);

    console.log("file saved")
  }

  async function reloadFile() {
    if (dirtyRef.current) {
      const confirmed = await showDialog(async () => await window.confirm(i18n.t('reloadConfirm')));
      if (!confirmed) return;
    }

    await loadFile();
  }


  function togglePreview() {
    const next = !previewVisible;
    setPreviewVisible(next);
    config.previewVisible = next;
    config.save();
  }

  async function handlePreviewClick(e) {
    // 点击图片，使用系统默认关联程序打开
    const img = e.target.closest("img");
    const anchor = e.target.closest("a");

    // only img and not enclosed by <a></a> tag, then try open img
    // img没被a标签包裹则打开图片
    if (img && !anchor && previewRef.current?.contains(img)) {
      const path = img.dataset.localPath ?? img.src;

      if (!path) return;

      e.preventDefault();

      try {
        await open(path);
      } catch (error) {
        console.error("Failed to open image:", error);
      }

      return;
    }


    // 后续代码处理 "超链接" 或 "被超链接包裹的图片（打开链接而不是图片本身）"

    if (!anchor || !previewRef.current?.contains(anchor)) return;

    const href = anchor.getAttribute("href");

    // 保留页面内部锚点跳转，不过好像没什么用？
    if (!href || href.startsWith("#")) return;

    try {
      // External links
      // 和 tauri.conf.json 中的 plugins.shell.open 正则应该匹配
      if (/^(https?:|mailto:|tel:)/i.test(href)) {
        e.preventDefault();

        await open(href);
        return;
      }

      // Local file links
      const cleanHref = decodeURIComponent(href.split(/[?#]/)[0]);
      if (!cleanHref) return;

      e.preventDefault();

      const targetPath = await resolve(
        await dirname(filePath),
        cleanHref
      );

      const extension = targetPath
        .slice(targetPath.lastIndexOf("."))
        .toLowerCase();

      const textExtensions = [".txt", ".md", ".markdown"];

      if (textExtensions.includes(extension)) {
        await invoke("open_text_file", {
          filePath: targetPath,
          configPath: argConfigPath || null,
        });
      } else {
        await open(targetPath);
      }

    } catch (error) {
      console.error("Failed to open link:", error);
    }
  }

  async function goToLine(view) {
    const lineCount = view.state.doc.lines;

    // 这里不能用t，必须用i18n.t，不然改语言后必须重启才能生效
    const input = await showDialog(async () => await prompt(`${i18n.t('enterLineNum')} (1-${lineCount})`));

    if (!input) return;

    // Number() 会尝试转换输入为数字，无效会NaN，
    // 不会报错，小数也会转换，所以后面要判断
    const lineNumber = Number(input);
    // 判断，若非整数则返回
    if (!Number.isInteger(lineNumber)) return;

    const targetLine = Math.max(1, Math.min(lineNumber, lineCount));

    const line = view.state.doc.line(targetLine);

    view.dispatch({
      selection: { anchor: line.from },
      // try scroll to center of view
      // 尝试滚动目标位置到视图中央
      effects: EditorView.scrollIntoView(line.from, { y: 'center' })
    });

    view.focus();
  }

  function canUndo(viewState) {
    return undoDepth(viewState) > 0
  }

  function canRedo(viewState) {
    return redoDepth(viewState) > 0
  }
  
  const doUndo = async () => {
    const view = viewRef.current;
    if (!view || !canUndo(view.state)) {
      return;
    }
    await savePos({ saveConfig: false })
    undo(view)
    restorePos()
  }

  const doRedo = async () => {
    const view = viewRef.current;
    if (!view || !canRedo(view.state)) {
      return;
    }
    await savePos({ saveConfig: false })
    redo(view)
    restorePos()
  }

  return (
    <div className="app">
      <header className="toolbar">
        <div className="brand">
          <span className="filename">
            {/* 看保存按钮是否可用就知道有没保存了，不需要文件名加星号 */}
            {/* {dirty ? "* " : ""} */}
            {filename}
          </span>
          <span className="filepath">
            {filePath}
          </span>
        </div>

        <div className="toolbar-actions">
          <button
            title={i18n.t('save')}
            aria-label={i18n.t('save')}
            disabled={!dirty}
            onMouseDown={(e) => e.preventDefault()}
            onClick={saveFile}
          >
            <Save size={btnSize} />
          </button>

          <button
            title={i18n.t('reload')}
            aria-label={i18n.t('reload')}
            onMouseDown={(e) => e.preventDefault()}
            onClick={reloadFile}
          >
            <RefreshCw size={btnSize} />
          </button>

          <button
            className={previewVisible ? "primary" : ""}
            title={`${i18n.t('togglePreview')} (${shortcutKeyPreviewVisible})`}
            aria-label={`${i18n.t('togglePreview')} (${shortcutKeyPreviewVisible})`}
            onMouseDown={(e) => e.preventDefault()}
            onClick={togglePreview}
          >
            {previewVisible ? <Eye size={btnSize} /> : <EyeOff size={btnSize} />}
          </button>

          <hr />

          <button
            title={i18n.t('undo')}
            aria-label={i18n.t('undo')}
            disabled={!viewRef.current || !canUndo(viewRef.current.state)}
            onMouseDown={(e) => e.preventDefault()}
            onClick={doUndo}
          >
            <Undo2 size={btnSize} />
          </button>

          <button
            title={i18n.t('redo')}
            aria-label={i18n.t('redo')}
            onMouseDown={(e) => e.preventDefault()}
            disabled={!viewRef.current || !canRedo(viewRef.current.state)}
            onClick={doRedo}
          >
            <Redo2 size={btnSize} />
          </button>
          <hr />

          <button
            className={wordWrap ? "primary" : ""}
            title={i18n.t('softWrap')}
            aria-label={i18n.t('softWrap')}
            onMouseDown={(e) => e.preventDefault()}
            onClick={() => {
              const next = !wordWrap;
              setWordWrap(next);
              toggleLineWrapping(next);
              config.wordWrap = next;
              config.save();
            }}
          >
            <WrapText size={btnSize} />
          </button>

          <button
            title={i18n.t('theme')}
            aria-label={i18n.t('theme')}
            onMouseDown={(e) => e.preventDefault()}
            onClick={() => changeTheme(theme === "light" ? "dark" : "light")}
          >
            {theme === "light" ? <Moon size={btnSize} /> : <Sun size={btnSize} />}
          </button>

          <div className="language-container">
            <button
              title={i18n.t('language')}
              aria-label={i18n.t('language')}
              onMouseDown={(e) => e.preventDefault()}
              onClick={() => setShowLanguageMenu(!showLanguageMenu)}
            >
              <Languages size={btnSize} />
            </button>

            {showLanguageMenu && (
              <div className="language-menu">
                {Object.entries(supportedLanguagesAndAuto).map(([key, value]) => (
                  <button
                    key={key}
                    className={config.language === key ? "active" : ""}
                    onMouseDown={(e) => e.preventDefault()}
                    onClick={() => {
                      changeLanguage(key);
                      setShowLanguageMenu(false);
                    }}
                  >
                    {i18n.t(value.langKey)}
                  </button>
                ))}
              </div>
            )}
          </div>


        </div>
      </header>

      <main className="workspace">
        <section className="editor-pane">
          <div
            className="editor-container"
            ref={editorRef}
            style={{
              "--editor-zoom": `${editorZoom}%`,
              "--editor-font-size": `${14 * editorZoom / 100}px`
            }}
          />
        </section>

        <section 
          className={`preview-pane ${previewVisible ? "" : "hidden"}`}
          ref={previewRef}
          onClick={handlePreviewClick}
        >
          <article
            className="markdown-body"
            style={{ fontSize: `${16 * previewZoom / 100}px` }}
            dangerouslySetInnerHTML={{
              __html: html,
            }}
          />
        </section>
      </main>

      <footer className="statusbar">
        <span>
          {selectedCharCount > 0
            ? `${selectedCharCount}/${charCount}`
            : charCount}
        </span>

        <div className="language-container">
          <span
            onMouseDown={(e) => e.preventDefault()}
            onClick={() => setShowLineBreakMenu(!showLineBreakMenu)}
            style={{ cursor: "pointer" }}
          >
            {lineBreak}
          </span>

          {showLineBreakMenu && (
            <div className="language-menu line-break-menu">
              <button
                className={lineBreak === "LF" ? "active" : ""}
                onMouseDown={(e) => e.preventDefault()}
                onClick={() => changeLineBreak("LF")}
              >
                LF
              </button>

              <button
                className={lineBreak === "CRLF" ? "active" : ""}
                onMouseDown={(e) => e.preventDefault()}
                onClick={() => changeLineBreak("CRLF")}
              >
                CRLF
              </button>
            </div>
          )}
        </div>
      </footer>
    </div>
  );
}
