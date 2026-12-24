import hljs from "highlight.js";
import "highlight.js/styles/github.css";
import { syntaxHighlighting, defaultHighlightStyle } from "@codemirror/language";
import { useEffect, useRef, useState } from "react";
import { EditorView, basicSetup } from "codemirror";
import { markdown } from "@codemirror/lang-markdown";
import { undo, redo } from "@codemirror/commands";
import { marked } from "marked";
import DOMPurify from "dompurify";
import {
  readTextFile,
  writeTextFile,
} from "@tauri-apps/plugin-fs";
import "./App.css";
import { useTranslation } from 'react-i18next';
import config from './config/config.js'
import { Undo2, Redo2, Save } from 'lucide-react'
import { invoke } from '@tauri-apps/api/core'

const args = await invoke('get_launch_args')
console.log(args.file)
console.log(args.config)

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
    config.language = lang

    // 保存
    config.save()
  };

  const editorRef = useRef(null);
  const viewRef = useRef(null);
  const contentRef = useRef("");

  const [content, setContent] = useState("");

  const [filePath, setFilePath] = useState(null);
  const [dirty, setDirty] = useState(false);

  let lineBreak = "\n";
  let lineBreakDisplay = "LF";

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
    const filePath = file;
    await writeTextFile(filePath, contentRef.current);

    setFilePath(filePath);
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


      if (key === "z" && !e.shiftKey) {
        e.preventDefault();

        if (viewRef.current) {
          undo(viewRef.current);
        }
      }

      if (key === "y" || (e.shiftKey && key === "z")) {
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
    : "new.md";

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
          <select
            value={i18n.language}
            onChange={(e) => changeLanguage(e.target.value)}
          >
            <option value="zh-CN">{t('langChinese')}</option>
            <option value="en-US">{t('langEnglish')}</option>
          </select>
          
          <hr />

          <button
            title={t('undo')}
            aria-label={t('undo')}
            onClick={() =>
              viewRef.current &&
              undo(viewRef.current)
            }
          >
            <Undo2 size={18} />
          </button>

          <button
            title={t('redo')}
            aria-label={t('redo')}
            onClick={() =>
              viewRef.current &&
              redo(viewRef.current)
            }
          >
            <Redo2 size={18} />
          </button>
  
          <button
            className="primary"
            title={t('save')}
            aria-label={t('save')}
            onClick={saveFile}
          >
            <Save size={18} />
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
        <span></span>
        <span>{lineBreakDisplay}</span>
      </footer>
    </div>
  );
}
