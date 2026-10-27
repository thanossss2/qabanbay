#!/usr/bin/env python3
"""Real Chromium walkthrough using keyboard input and opt-in read-only QA state."""
import argparse
import asyncio
import functools
import http.server
import json
import threading
import time
from pathlib import Path
from playwright.async_api import async_playwright

ROOT = Path(__file__).resolve().parents[1]

class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_args):
        pass

async def run(port):
    shots = ROOT / 'build/qa'
    shots.mkdir(exist_ok=True)
    errors = []
    async with async_playwright() as p:
        browser = await p.chromium.launch(executable_path='/usr/bin/chromium', headless=True,
            args=['--no-sandbox', '--disable-dev-shm-usage', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        page = await browser.new_page(viewport={'width': 1280, 'height': 720})
        page.on('pageerror', lambda error: errors.append(str(error)))
        await page.goto(f'http://127.0.0.1:{port}/%D0%9A%D0%B0%D0%B1%D0%B0%D0%BD%D0%B1%D0%B0%D0%B9%20%E2%80%94%20%D1%83%D1%80%D0%BE%D0%B2%D0%B5%D0%BD%D1%8C%201.html?qa=1')
        # The entire game must work after the document is loaded, with network disabled.
        await page.context.set_offline(True)
        await page.get_by_role('button', name='Играть', exact=True).click()
        await page.wait_for_function('window.__gameReady && window.__qabanbayState', timeout=90000)
        await page.screenshot(path=str(shots / '01-title.png'))
        for _ in range(4):
            await page.keyboard.press('Enter')
            await page.wait_for_timeout(100)
        await page.screenshot(path=str(shots / '02-start.png'))
        await page.keyboard.press('Escape')
        await page.wait_for_timeout(100)
        state = await page.evaluate('window.__qabanbayState')
        assert state['paused'], 'Escape must pause the level'
        await page.screenshot(path=str(shots / '03-pause.png'))
        await page.keyboard.press('Enter')
        held = set()
        captured = set()
        deadline = time.monotonic() + 180
        while time.monotonic() < deadline:
            state = await page.evaluate('window.__qabanbayState')
            desired = set()
            phase = state['phase']
            if phase == 'EXPLORE':
                x = state['x']
                desired.add('d')
                if (895 < x < 1150) or (1845 < x < 2110) or (2675 < x < 2940):
                    desired.add('Space')
                if 1250 < x < 1500:
                    desired.add('j')
            elif phase == 'ENCOUNTER':
                await page.screenshot(path=str(shots / '04-encounter.png'))
                await page.keyboard.press('Enter')
            elif phase == 'FIGHT':
                distance = state['boar_x'] - state['x']
                if state['boar_state'] in ['approach', 'recover']:
                    if abs(distance) > 135 or distance * state['facing'] <= 0:
                        desired.add('d' if distance > 0 else 'a')
                    desired.add('j')
                if state['boar_state'] == 'windup' and state['boar_timer'] < .25:
                    desired.add('Space')
                if 'fight' not in captured and state['boar_hp'] < 8:
                    await page.screenshot(path=str(shots / '05-fight.png'))
                    captured.add('fight')
            elif phase == 'OUTRO':
                await page.keyboard.press('Enter')
            elif phase == 'WON':
                await page.screenshot(path=str(shots / '06-results.png'))
                break
            elif phase == 'LOST':
                raise AssertionError(f'Walkthrough died: {state}')
            for key in held - desired:
                await page.keyboard.up(key)
            for key in desired - held:
                await page.keyboard.down(key)
            held = desired
            await page.wait_for_timeout(35)
        assert state['phase'] == 'WON', f'Walkthrough did not finish: {state}'
        assert state['completed'] and state['collected'] == 6, state
        logs = await page.evaluate('window.__gameLogs')
        assert not errors, errors
        assert not any('SCRIPT ERROR' in line or line.startswith('ERROR:') for line in logs), logs
        report = {'offline': True, 'state': state, 'errors': errors, 'logs': logs}
        (shots / 'browser-report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2))
        print(json.dumps(report, ensure_ascii=False), flush=True)
        await browser.close()

def main():
    handler = functools.partial(QuietHandler, directory=str(ROOT / 'build'))
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        asyncio.run(run(server.server_port))
    finally:
        server.shutdown()

if __name__ == '__main__':
    main()
