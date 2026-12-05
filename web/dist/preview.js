const preview = document.querySelector('#file-preview');
const title = document.querySelector('#preview-title');
const content = document.querySelector('#preview-content');
const download = document.querySelector('#preview-download');
let request;

preview.addEventListener('close', () => request?.abort());

for (const link of document.querySelectorAll('.downloads a, a[data-preview]')) {
    link.addEventListener('click', async (event) => {
        if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey || location.protocol === 'file:') return;
        event.preventDefault();
        request?.abort();
        const controller = new AbortController();
        request = controller;
        const group = link.closest('p')?.querySelector('b');
        title.textContent = group ? `${group.textContent} · ${link.textContent}` : link.textContent;
        download.href = link.href;
        content.textContent = 'Načítám soubor…';
        preview.showModal();
        try {
            const response = await fetch(link.href, { signal: controller.signal });
            if (!response.ok) throw new Error('Soubor se nepodařilo načíst.');
            const bytes = await response.arrayBuffer();
            if (!controller.signal.aborted) content.textContent = new TextDecoder('utf-8').decode(bytes);
        } catch {
            if (!controller.signal.aborted) content.textContent = 'Náhled se nepodařilo načíst. Soubor můžete stáhnout.';
        }
    });
}
