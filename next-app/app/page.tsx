import styles from "./page.module.css";

const topics = [
  {
    accent: "var(--orange)",
    title: "Tools",
    body: "Functions a model can call to act on the world: query a database, hit an API, run a script.",
  },
  {
    accent: "var(--blue)",
    title: "Resources",
    body: "Read-only context a server exposes, such as files, records or documents, addressed by URI.",
  },
  {
    accent: "var(--green)",
    title: "Prompts",
    body: "Reusable, parameterised templates that a client can offer to users as ready-made workflows.",
  },
];

export default function Home() {
  return (
    <div className={styles.page}>
      <header className={styles.nav}>
        <span className={styles.brand}>MCP Crash Course</span>
        <nav className={styles.links}>
          <a href="#topics">Topics</a>
          <a href="#start">Get started</a>
        </nav>
      </header>

      <main className={styles.main}>
        <section className={styles.hero}>
          <p className={styles.eyebrow}>Model Context Protocol</p>
          <h1 className={styles.title}>
            Connect models to the tools and data they need.
          </h1>
          <p className={styles.lead}>
            A hands-on walkthrough of building MCP servers in Python, from a
            first tool to resources and prompts.
          </p>
          <div className={styles.ctas}>
            <a id="start" className={styles.primary} href="#topics">
              Start learning
            </a>
            <a
              className={styles.secondary}
              href="https://modelcontextprotocol.io"
              target="_blank"
              rel="noopener noreferrer"
            >
              Read the spec
            </a>
          </div>
        </section>

        <section id="topics" className={styles.grid}>
          {topics.map((t) => (
            <article key={t.title} className={styles.card}>
              <span
                className={styles.dot}
                style={{ background: t.accent }}
                aria-hidden
              />
              <h2>{t.title}</h2>
              <p>{t.body}</p>
            </article>
          ))}
        </section>
      </main>

      <footer className={styles.footer}>Built with Next.js App Router</footer>
    </div>
  );
}
