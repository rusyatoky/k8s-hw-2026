import base64,subprocess
from playwright.sync_api import sync_playwright
password=base64.b64decode(subprocess.check_output(['kubectl','get','secret','notes-minio-login','-o','jsonpath={.data.MINIO_ROOT_PASSWORD}'])).decode()
with sync_playwright() as p:
    browser=p.chromium.launch(channel="chrome",args=["--no-sandbox"])
    page=browser.new_page(viewport={"width":1440,"height":920})
    page.goto("http://127.0.0.1:9001")
    page.locator('input:not([type=password])').first.fill('student')
    page.locator('input[type=password]').fill(password)
    page.locator('input[type=password]').press('Enter')
    page.wait_for_url(lambda url: '/login' not in url)
    page.goto('http://127.0.0.1:9001/browser/notes')
    page.get_by_text('lecture.txt',exact=True).first.wait_for()
    page.screenshot(path='screenshots/1.png')
    browser.close()
