(() => {
  const supportedLanguages = ["ja", "en"];
  const params = new URLSearchParams(location.search);
  const storedLanguage = localStorage.getItem("cubeGamesLanguage");
  let currentLanguage = supportedLanguages.includes(params.get("lang"))
    ? params.get("lang")
    : (supportedLanguages.includes(storedLanguage) ? storedLanguage : "ja");

  window.setMobileTab = tabName => {
    const supportedTabs = ["board", "cube", "game", "settings"];
    const tab = supportedTabs.includes(tabName) ? tabName : "settings";
    location.href = `index.html?tab=${tab}&lang=${currentLanguage}`;
  };

  function applyLanguage(language) {
    currentLanguage = supportedLanguages.includes(language) ? language : "ja";
    document.documentElement.lang = currentLanguage;
    localStorage.setItem("cubeGamesLanguage", currentLanguage);

    document.querySelectorAll(".locale-content").forEach(content => {
      content.hidden = content.lang !== currentLanguage;
    });

    document.querySelectorAll("[data-language-choice]").forEach(button => {
      button.setAttribute("aria-pressed", String(button.dataset.languageChoice === currentLanguage));
    });

    document.querySelectorAll("[data-preserve-language]").forEach(link => {
      const url = new URL(link.getAttribute("href"), location.href);
      url.searchParams.set("lang", currentLanguage);
      link.href = url.pathname.split("/").pop() + url.search + url.hash;
    });

    const title = document.querySelector(`.locale-content[lang="${currentLanguage}"] h1`);
    if (title) {
      document.title = `${title.textContent} | 3D Cube Games`;
    }
  }

  document.querySelectorAll("[data-language-choice]").forEach(button => {
    button.addEventListener("click", () => applyLanguage(button.dataset.languageChoice));
  });

  applyLanguage(currentLanguage);
})();
