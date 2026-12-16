'use strict';

const fs = require('node:fs');
const path = require('node:path');

// Single-line inline links, including images, optional titles and balanced (name) in paths.
const link = /(?<!\\)\[((?:\\.|[^\[\]\\])*)\]\(\s*(?:<([^>]*)>|((?:\\.|[^\s()\\]|\([^()]*\))*))(?:\s+(?:"[^"]*"|'[^']*'|\([^)]*\)))?\s*\)/g;

function parseDocument(filename) {
    const anchors = new Set();
    const links = [];
    const samples = [];
    const rows = [];
    let fence;
    const lines = fs.readFileSync(filename, 'utf8').replace(/^\uFEFF/, '').split(/\r?\n/);
    for (const [index, line] of lines.entries()) {
        if (fence) {
            if (fence.end.test(line)) {
                if (fence.lua) samples.push({ line: fence.line, code: lines.slice(fence.line, index).join('\n') });
                fence = null;
            }
            continue;
        }
        const opening = line.match(/^ {0,3}(`{3,}|~{3,})(.*)$/);
        if (opening) {
            const marker = opening[1];
            fence = {
                end: new RegExp(`^ {0,3}${marker[0]}{${marker.length},}\\s*$`),
                line: index + 1,
                lua: /^lua(?:\s|$)/i.test(opening[2].trim()),
            };
            continue;
        }

        const firstCell = line.match(/^ {0,3}\|\s*`([^`]+)`\s*\|/);
        if (firstCell) rows.push({ line: index + 1, code: firstCell[1] });
        const heading = line.match(/^ {0,3}#{1,6}\s+(.*)/);
        if (heading) {
            const slug = heading[1].replace(/\s+#+\s*$/, '').trim()
                .replace(link, '$1').replace(/<[^>]+>/g, '')
                .replace(/(?<!\w)(_+)(.+?)\1(?!\w)/g, '$2')
                .toLowerCase().replace(/[^\p{L}\p{M}\p{N}_ -]/gu, '').replace(/ /g, '-');
            let id = slug;
            for (let n = 1; anchors.has(id); n++) id = `${slug}-${n}`;
            anchors.add(id);
        }
        const prose = line.replace(/(?<![\\`])(`+)(?!`).*?(?<!`)\1(?!`)/g, ' ');
        for (const [, , angle, bare] of prose.matchAll(link)) {
            const href = (angle ?? bare).replace(/\\([()<>])/g, '$1');
            if (!/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(href)) links.push({ line: index + 1, href });
        }
    }
    if (fence?.lua) samples.push({ line: fence.line, code: null });
    return { anchors, links, samples, rows };
}

function inside(base, target) {
    const relative = path.relative(base, target);
    return !path.isAbsolute(relative) && relative !== '..' && !relative.startsWith(`..${path.sep}`);
}

module.exports = function checkLinks(files, report, checkLua, checkRows, routes = new Map()) {
    const root = fs.realpathSync('.');
    const kb = path.join(root, 'KnowledgeBase');
    const documents = new Map();
    let count = 0;

    function document(target) {
        const name = path.relative(root, target).split(path.sep).join('/').toLowerCase();
        if (name === 'knowledgebase/native-key-actions.md') return null;
        if (!documents.has(target)) documents.set(target, parseDocument(target));
        return documents.get(target);
    }

    for (const file of files) {
        const source = path.resolve(root, file);
        const publicGuide = inside(kb, source);
        const boundary = publicGuide ? kb : root;
        const outside = publicGuide ? 'outside KnowledgeBase' : 'outside checkout';
        if (!inside(boundary, source) || !fs.existsSync(source)) {
            report(file, 1, `Missing document or ${outside}: ${file}`);
            continue;
        }
        const realSource = fs.realpathSync(source);
        if (!inside(boundary, realSource)) {
            report(file, 1, `Document ${outside}: ${file}`);
            continue;
        }
        const sourceDoc = document(realSource);
        if (!sourceDoc) continue;
        if (checkRows) checkRows(file, sourceDoc.rows);
        const required = new Set(Array.from(routes.get(file) ?? [], target => path.resolve(root, target)));
        for (const { line, code } of sourceDoc.samples) {
            if (code === null) report(file, line, 'Unclosed Lua code fence');
            else if (checkLua) checkLua(file, line, code);
        }
        for (const { line, href } of sourceDoc.links) {
            count++;
            let pathname, fragment;
            try {
                const [url, hash = ''] = href.split(/#(.*)/);
                pathname = decodeURIComponent(url.split('?')[0]).replace(/\\/g, '/');
                fragment = decodeURIComponent(hash);
            } catch {
                report(file, line, `Invalid percent encoding in link: ${href}`);
                continue;
            }
            const target = pathname ? path.resolve(path.dirname(source), pathname) : source;
            if (!inside(boundary, target)) {
                report(file, line, `Link ${outside}: ${href}`);
                continue;
            }
            if (!fs.existsSync(target)) {
                report(file, line, `Missing link target: ${href}`);
                continue;
            }
            const real = fs.realpathSync(target);
            if (!inside(boundary, real)) {
                report(file, line, `Link ${outside}: ${href}`);
                continue;
            }
            if (fragment && /\.(?:md|mdown|markdown)$/i.test(real) && fs.statSync(real).isFile()) {
                const doc = document(real);
                if (doc && !doc.anchors.has(fragment)) {
                    report(file, line, `Missing heading anchor: ${href}`);
                    continue;
                }
            }
            required.delete(target);
        }
        for (const target of required) report(file, 1, `No linked route to ${path.relative(root, target)}`);
    }
    return count;
};
