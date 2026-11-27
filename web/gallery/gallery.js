// Art gallery page. Reads window.GALLERY (art.js, written by tools/gen_gallery.gd) and renders
// tabs, card grids, and a full-screen viewer. Links: #<tab> opens a tab, #<tab>/<id> opens an image.
(function () {
	'use strict';

	const data = window.GALLERY;
	const main = document.getElementById('main');
	const tabBar = document.getElementById('tabs');
	const viewer = document.getElementById('viewer');
	const ALL = 'all';

	if (!data || !Array.isArray(data.tabs) || data.tabs.length === 0) {
		const note = document.createElement('p');
		note.className = 'notice';
		note.textContent = 'No art manifest found. Build the gallery with tools/gen_gallery.gd.';
		main.appendChild(note);
		return;
	}

	const tabs = data.tabs;
	const tabById = new Map(tabs.map((tab) => [tab.id, tab]));
	const allItems = tabs.flatMap((tab) => tab.items.map((item) => Object.assign({ shape: tab.shape, tabLabel: tab.label }, item)));
	let current = ALL;
	let list = allItems;
	let index = -1;
	let lastFocus = null;

	// ---------- Header ----------

	if (data.game) {
		document.getElementById('game-name').textContent = data.game;
		document.getElementById('footer-game').textContent = data.game;
		document.title = 'Art Gallery · ' + data.game;
	}
	if (data.version) {
		document.getElementById('footer-version').textContent = 'v' + data.version;
	}
	document.getElementById('summary').textContent = tabs
		.map((tab) => tab.items.length + ' ' + (tab.items.length === 1 ? singular(tab.label) : tab.label).toLowerCase())
		.join('  ·  ');

	function singular(label) {
		if (label.endsWith('ies')) return label.slice(0, -3) + 'y';
		if (label.endsWith('sses') || label.endsWith('oes')) return label.slice(0, -2);
		if (label.endsWith('s') && label !== 'More') return label.slice(0, -1);
		return label;
	}

	// ---------- Tabs ----------

	const tabButtons = [{ id: ALL, label: 'All', count: allItems.length }]
		.concat(tabs.map((tab) => ({ id: tab.id, label: tab.label, count: tab.items.length })))
		.map((tab) => {
			const button = el('button', 'tab');
			button.type = 'button';
			button.id = 'tab-' + tab.id;
			button.setAttribute('role', 'tab');
			button.setAttribute('aria-controls', 'main');
			button.dataset.tab = tab.id;
			button.append(document.createTextNode(tab.label), el('span', 'count', String(tab.count)));
			button.addEventListener('click', () => {
				go(tab.id);
				history.replaceState(null, '', '#' + tab.id);
				// Once the tab bar is stuck to the top, start the new tab at its first row.
				const hero = document.querySelector('.hero');
				const top = hero.offsetTop + hero.offsetHeight;
				if (window.scrollY > top) window.scrollTo({ top: top });
			});
			tabBar.appendChild(button);
			return button;
		});

	tabBar.addEventListener('keydown', (event) => {
		const at = tabButtons.indexOf(document.activeElement);
		if (at < 0) return;
		let to = -1;
		if (event.key === 'ArrowRight') to = (at + 1) % tabButtons.length;
		else if (event.key === 'ArrowLeft') to = (at - 1 + tabButtons.length) % tabButtons.length;
		else if (event.key === 'Home') to = 0;
		else if (event.key === 'End') to = tabButtons.length - 1;
		if (to < 0) return;
		event.preventDefault();
		tabButtons[to].focus();
		tabButtons[to].click();
	});

	function go(tabId) {
		current = tabById.has(tabId) ? tabId : ALL;
		for (const button of tabButtons) {
			const on = button.dataset.tab === current;
			button.setAttribute('aria-selected', String(on));
			button.tabIndex = on ? 0 : -1;
		}
		main.setAttribute('aria-labelledby', 'tab-' + current);
		const shown = current === ALL ? tabs : [tabById.get(current)];
		list = current === ALL ? allItems : allItems.filter((item) => item.tab === current);
		main.replaceChildren(...shown.map(renderSection));
	}

	// ---------- Sections and cards ----------

	function renderSection(tab) {
		const section = el('section', 'section');
		section.dataset.tab = tab.id;
		const head = el('div', 'section-head');
		head.append(el('h2', null, tab.label), el('p', null, tab.blurb || ''));
		const grid = el('div', 'grid ' + tab.shape);
		for (const item of list.filter((entry) => entry.tab === tab.id)) {
			grid.appendChild(renderCard(item));
		}
		section.append(head, grid);
		return section;
	}

	function renderCard(item) {
		const card = el('button', 'card');
		card.type = 'button';
		card.dataset.tab = item.tab;
		card.setAttribute('aria-label', item.name + ', view larger');
		const art = el('div', 'art');
		const img = document.createElement('img');
		img.src = item.file;
		img.alt = item.name;
		img.loading = 'lazy';
		img.decoding = 'async';
		if (item.width && item.height) {
			img.width = item.width;
			img.height = item.height;
		}
		art.appendChild(img);
		const info = el('div', 'info');
		info.appendChild(el('h3', 'name', item.name));
		if (item.tags && item.tags.length) info.appendChild(tagList(item.tags));
		if (item.text) info.appendChild(el('p', 'text', item.text));
		card.append(art, info);
		card.addEventListener('click', () => open(list.indexOf(item), card));
		return card;
	}

	function tagList(tags) {
		const ul = el('ul', 'tags');
		for (const tag of tags) ul.appendChild(el('li', null, tag));
		return ul;
	}

	// ---------- Viewer ----------

	const viewerImg = document.getElementById('viewer-img');
	const viewerArt = document.getElementById('viewer-art');

	function open(at, from) {
		if (at < 0 || at >= list.length) return;
		lastFocus = from || document.activeElement;
		index = at;
		show();
		if (!viewer.open) viewer.showModal();
	}

	function show() {
		const item = list[index];
		viewer.dataset.tab = item.tab;
		viewer.dataset.shape = item.shape;
		viewerImg.src = item.file;
		viewerImg.alt = item.name;
		document.getElementById('viewer-tab').textContent = item.tabLabel;
		document.getElementById('viewer-name').textContent = item.name;
		document.getElementById('viewer-tags').replaceChildren(...(item.tags || []).map((tag) => el('li', null, tag)));
		document.getElementById('viewer-text').textContent = item.text || '';
		const skills = item.skills || [];
		document.getElementById('viewer-skills-wrap').hidden = skills.length === 0;
		document.getElementById('viewer-skills').replaceChildren(...skills.map((skill) => el('li', null, skill)));
		document.getElementById('viewer-count').textContent = (index + 1) + ' / ' + list.length;
		document.getElementById('viewer-size').textContent = item.width ? item.width + ' × ' + item.height : '';
		document.getElementById('viewer-open').href = item.file;
		history.replaceState(null, '', '#' + (current === ALL ? ALL : item.tab) + '/' + item.id);
		for (const near of [list[index + 1], list[index - 1]]) {
			if (near) new Image().src = near.file;
		}
	}

	function step(by) {
		if (!viewer.open || list.length === 0) return;
		index = (index + by + list.length) % list.length;
		show();
	}

	viewer.addEventListener('close', () => {
		history.replaceState(null, '', '#' + current);
		if (lastFocus && document.contains(lastFocus)) lastFocus.focus();
	});
	document.getElementById('viewer-close').addEventListener('click', () => viewer.close());
	document.getElementById('viewer-prev').addEventListener('click', () => step(-1));
	document.getElementById('viewer-next').addEventListener('click', () => step(1));
	let swipeX = null;
	let swiped = false;
	viewerArt.addEventListener('pointerdown', (event) => {
		swipeX = event.clientX;
		swiped = false;
	});
	viewerArt.addEventListener('pointerup', (event) => {
		if (swipeX === null) return;
		const dx = event.clientX - swipeX;
		swipeX = null;
		if (Math.abs(dx) > 48) {
			swiped = true;
			step(dx < 0 ? 1 : -1);
		}
	});
	viewer.addEventListener('click', (event) => {
		// Clicking the empty space around the art closes the viewer (a swipe is not a click).
		if (swiped) {
			swiped = false;
			return;
		}
		if (event.target === viewer || event.target.classList.contains('viewer-inner') || event.target === viewerArt) {
			viewer.close();
		}
	});
	viewer.addEventListener('keydown', (event) => {
		if (event.key === 'ArrowRight') { event.preventDefault(); step(1); }
		else if (event.key === 'ArrowLeft') { event.preventDefault(); step(-1); }
	});

	// ---------- Routing ----------

	function route() {
		const [tabId, itemId] = decodeURIComponent(location.hash.slice(1)).split('/');
		go(tabId || ALL);
		if (itemId) {
			const at = list.findIndex((item) => item.id === itemId);
			if (at >= 0) open(at, null);
		} else if (viewer.open) {
			viewer.close();
		}
	}

	window.addEventListener('hashchange', route);
	route();

	function el(tag, className, text) {
		const node = document.createElement(tag);
		if (className) node.className = className;
		if (text !== undefined) node.textContent = text;
		return node;
	}
}());
