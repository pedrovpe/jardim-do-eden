/* In-room reference tabs: load on first visit and preserve the document on tab switches. */
window.ParagonCatalogs={
 show(panel,visible){if(!panel)return;panel.hidden=!visible;if(!visible)return;const frame=panel.querySelector('iframe[data-catalog-src]');if(frame&&!frame.hasAttribute('src'))frame.setAttribute('src',frame.dataset.catalogSrc)}
};
