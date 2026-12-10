"""Offline browser smoke test. All responses are explicit fixtures, not a FiveM integration test."""
import json,time,os
from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).resolve().parents[1]
output=Path(os.environ.get('MARKET_TEST_OUTPUT','/tmp/market-preview')); output.mkdir(parents=True,exist_ok=True)
now=int(time.time()); tid='11111111-1111-1111-1111-111111111111'; cid='22222222-2222-2222-2222-222222222222'
terms={'fee':500,'step':100,'window':30,'extension':300,'max':100000000,'min':1,'quantity':100,'fixed':[3600,86400,259200],'auction':[300,900,1800]}
base=dict(id=tid,item='radio',label='Радио (Дигитално)',category='Електроника',quantity=1,metadata={'serial':'RT-88429','durability':98},seller_name='Valko',kind='auction',price=8000,bid_amount=12000,min_step=100,max_bid=100000000,fee_bps=500,status='active',ends_at=now+1200,locked=0,mine=False,leading=False,created_at=now-20)
rows=[dict(base,id=f'{i:08d}-1111-1111-1111-111111111111',item=item,label=label,quantity=q,price=price,bid_amount=12000 if k=='auction' else 0,kind=k,metadata=base['metadata'] if k=='auction' else {}) for i,(item,label,q,price,k) in enumerate([('repairkit','Ремонтен комплект',5,2500,'fixed'),('radio','Радио (Дигитално)',1,8000,'auction'),('water','Минерална вода',10,400,'fixed'),('bandage','Медицински комплект',3,750,'fixed'),('phone','Мобилен телефон',1,6500,'fixed'),('binoculars','Бинокъл',1,2500,'fixed')],1)]
claim=dict(id=cid,lot_id=tid,kind='money',reason='proceeds',amount=18500,label='Ремонтен комплект',item='repairkit',locked=0,created_at=now,metadata={})
writes=[]
with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path='/usr/bin/chromium',args=['--no-sandbox'])
    for w,h in [(1920,1080),(1366,768)]:
        page=browser.new_page(viewport={'width':w,'height':h})
        def handle(b,kind):
            action=b.get('action')
            if kind=='write':
                writes.append(b); return {'ok':True,'data':{'lot':tid}}
            if kind=='close': return {'ok':True}
            if action=='summary': result={'claims':[claim],'count':1,'bank':427850,'categories':['Електроника','Инструменти']}
            elif action=='detail': result=dict(next((r for r in rows if r['id']==b.get('id')),base),bids=[{'bidder_name':'Bacho','amount':12000,'created_at':now-45},{'bidder_name':'Kiko','amount':11900,'created_at':now-80}])
            elif action=='inventory': result={'items':[{'token':'slot-token','slot':2,'item':'radio','label':'Радио','count':1,'metadata':base['metadata']}],'terms':terms}
            elif b.get('view')=='claims': result={'rows':[claim],'more':False,'page':1}
            elif b.get('view')=='history': result={'rows':[dict(rows[0],status='sold',closed_at=now-20)],'more':False,'page':1}
            else: result={'rows':rows,'more':False,'page':1}
            return {'ok':True,'data':{'result':result,'serverTime':now}}
        page.expose_function('fixture',handle)
        html=(root/'web/dist/index.html').read_text().replace('<link rel="stylesheet" href="style.css">','<style>'+(root/'web/dist/style.css').read_text()+'</style>').replace('<script src="app.js"></script>','')
        page.set_content(html)
        page.evaluate("window.fetch=async (url,options)=>({json:()=>window.fixture(JSON.parse(options.body),url.split('/').pop())})")
        page.add_script_tag(content=(root/'web/dist/app.js').read_text()); assert page.locator('#market').is_hidden()
        page.evaluate('(d)=>window.postMessage({type:"open",data:d},"*")',{'session':tid,'name':'Victor Example','bank':427850,'serverTime':now,'terms':terms})
        page.locator('.lotrow').first.wait_for(); page.locator('.lotrow').nth(1).click(); page.locator('[data-trade=bid]').wait_for()
        assert page.evaluate('getComputedStyle(document.body).backgroundColor')=='rgba(0, 0, 0, 0)'
        assert page.evaluate('getComputedStyle(document.documentElement).backgroundColor')=='rgba(0, 0, 0, 0)'
        box=page.locator('#market').bounding_box(); assert box['x']>0 and box['x']+box['width']<w
        page.screenshot(path=str(output/f'nui-{w}x{h}.png'),omit_background=True)
        page.locator('[data-trade=bid]').click(); page.locator('#bidAmount').fill('12100'); page.locator('#modalConfirm').click(); page.locator('#modal').wait_for(state='hidden'); assert writes[-1]['amount']==12100
        page.locator('#publish').click(); page.locator('#pubItem').wait_for(); page.locator('#pubPrice').fill('500'); page.locator('#modalConfirm').click(); page.locator('#modal').wait_for(state='hidden'); assert writes[-1]['action']=='publish'
        page.locator('#sideNav [data-view=claims]').click(); page.locator('.claimrow button').click(); page.locator('#modalConfirm').click(); page.locator('#modal').wait_for(state='hidden'); assert writes[-1]['action']=='claim'
        page.keyboard.press('Escape'); assert page.locator('#market').is_hidden(); page.close(); print(f'PASS: {w}x{h}, transparent, list/detail, bid, publish, claim, ESC (mock)')
    browser.close()
