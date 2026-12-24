import hljs from "highlight.js";
import "highlight.js/styles/github.css";
import { syntaxHighlighting, defaultHighlightStyle } from "@codemirror/language";
import { useEffect, useRef, useState } from "react";
import { EditorView, basicSetup } from "codemirror";
import { markdown } from "@codemirror/lang-markdown";
import { undo, redo } from "@codemirror/commands";
import { marked } from "marked";
import DOMPurify from "dompurify";
import { open, save } from "@tauri-apps/plugin-dialog";
import {
  readTextFile,
  writeTextFile,
} from "@tauri-apps/plugin-fs";
import "./App.css";
import { useTranslation } from 'react-i18next';
import config from './config/config.js'



marked.setOptions({
  breaks: true,
  gfm: true,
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

export default function App() {
  const { t, i18n } = useTranslation();

  const changeLanguage = (lang) => {
    i18n.changeLanguage(lang)

    // 修改
    config.language = 'en-US'

    // 保存
    config.save()
  };

  const editorRef = useRef(null);
  const viewRef = useRef(null);
  const contentRef = useRef("");

  const [content, setContent] = useState("");

  const [filePath, setFilePath] = useState(null);
  const [dirty, setDirty] = useState(false);

  // 初始化编辑器
  useEffect(() => {
    const view = new EditorView({
      doc: contentRef.current,
      extensions: [
        basicSetup,
        markdown(),

        syntaxHighlighting(defaultHighlightStyle),

        EditorView.updateListener.of((update) => {
          if (update.docChanged) {
            const text = update.state.doc.toString();

            contentRef.current = text;
            setContent(text);
            setDirty(true);
          }
        }),
      ],
      parent: editorRef.current,
    });

    viewRef.current = view;

    return () => {
      view.destroy();
      viewRef.current = null;
    };
  }, []);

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
  async function saveFile() {
    let path = filePath;

    if (!path) {
      path = await save({
        title: "保存 Markdown",
        defaultPath: "untitled.md",
        filters: [
          {
            name: "Markdown",
            extensions: ["md", "markdown"],
          },
        ],
      });

      if (!path) return;
    }

    await writeTextFile(path, contentRef.current);

    setFilePath(path);
    setDirty(false);
  }

  // 另存为
  async function saveAs() {
    const path = await save({
      title: "另存为",
      defaultPath: filePath || "untitled.md",
      filters: [
        {
          name: "Markdown",
          extensions: ["md", "markdown"],
        },
      ],
    });

    if (!path) return;

    await writeTextFile(path, contentRef.current);

    setFilePath(path);
    setDirty(false);
  }

  // 打开文件
  async function openFile() {
    if (dirty) {
      const confirmed = window.confirm(
        "当前文件有未保存的修改，确定放弃修改并打开新文件吗？"
      );

      if (!confirmed) return;
    }

    const path = await open({
      title: "打开 Markdown",
      multiple: false,
      filters: [
        {
          name: "Markdown",
          extensions: ["md", "markdown", "txt"],
        },
      ],
    });

    if (!path) return;

    const text = await readTextFile(path);

    setEditorContent(text);
    setFilePath(path);
    setDirty(false);
  }

  // 快捷键
  useEffect(() => {
    function handleKeyDown(e) {
      if (!(e.ctrlKey || e.metaKey)) return;

      const key = e.key.toLowerCase();

      if (key === "s") {
        e.preventDefault();
        saveFile();
      }

      if (key === "o") {
        e.preventDefault();
        openFile();
      }

      if (key === "z") {
        e.preventDefault();

        if (viewRef.current) {
          undo(viewRef.current);
        }
      }

      if (key === "y") {
        e.preventDefault();

        if (viewRef.current) {
          redo(viewRef.current);
        }
      }
    }

    window.addEventListener("keydown", handleKeyDown);

    return () => {
      window.removeEventListener("keydown", handleKeyDown);
    };
  }, [filePath, dirty]);

  // 预览 HTML 安全过滤
  const html = DOMPurify.sanitize(
    marked.parse(content)
  );

  const filename = filePath
    ? filePath.split(/[\\/]/).pop()
    : "未命名.md";

  return (
    <div className="app">
      <header className="toolbar">
        <div className="brand">
          <span className="brand-name">Markdown</span>

          <span className="filename">
            {filename}
            {dirty ? " *" : ""}
          </span>
        </div>

        <div className="toolbar-actions">

          <button onClick={() => changeLanguage('zh-CN')}>
            {t('langChinese')}
          </button>

          <button onClick={() => changeLanguage('en-US')}>
            {t('langEnglish')}
          </button>

          <hr />

          <button
            onClick={() =>
              viewRef.current &&
              undo(viewRef.current)
            }
          >
            {t('undo')}

          </button>

          <button
            onClick={() =>
              viewRef.current &&
              redo(viewRef.current)
            }
          >
            {t('redo')}

          </button>

          <button
            className="primary"
            onClick={saveFile}
          >
            {t('save')}

          </button>
        </div>
      </header>

      <main className="workspace">
        <section className="editor-pane">
          <div
            className="editor-container"
            ref={editorRef}
          />
        </section>

        <section className="preview-pane">
          <article
            className="markdown-body"
            dangerouslySetInnerHTML={{
              __html: html,
            }}
          />
        </section>
      </main>

      <footer className="statusbar">
        <span>
          {dirty ? "未保存" : "已保存"}
        </span>

        <span>Markdown</span>
      </footer>
    </div>
  );
}
