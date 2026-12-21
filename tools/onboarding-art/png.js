const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1029,height:1000}});
for(const k of ['one','three','five']){await p.setContent(`<html><body style="margin:0;background:transparent">${fs.readFileSync('scene_'+k+'.svg','utf8')}</body></html>`);
await p.screenshot({path:`../../apps/member/assets/onboarding/onboarding_${k}.png`,omitBackground:true,clip:{x:0,y:0,width:1029,height:1000}});}
await b.close();})();
