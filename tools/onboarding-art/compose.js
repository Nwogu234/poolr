const {peep}=require('./peep');const fs=require('fs');
const BB={Whatever:[-89,1145],PointingUp:[31,1157],ArmsCrossed:[42,1193],Dress:[16,1185],Turtleneck:[14,1185],Paper:[35,1170],PoloSweater:[9,1172],SportyShirt:[14,1180],StripedShirt:[30,1164],SweaterDots:[8,1192],ShirtFilled:[27,1178],DotJacket:[47,1158],BlazerBlackTee:[38,1173],Explaining:[46,1157]};
const W=1029,H=1000;
function place(p){ // p: {x: head centre in px, s: scale, flip, ...peep}
  const s=p.s, bottom=BB[p.body][1];
  const cx=470; // head centre in peep units
  const ty=H+6-bottom*s; // flat cut just below the edge
  const g=peep(p);
  return p.flip? `<g transform="translate(${p.x+cx*s} ${ty}) scale(${-s} ${s})">${g}</g>`
               : `<g transform="translate(${p.x-cx*s} ${ty}) scale(${s})">${g}</g>`;
}
const S={a:'#F6D2B8',b:'#E9B48C',c:'#C98B5E',d:'#A86B45',e:'#8A5638'};
const C={blue:'#184CB1',navy:'#0E1B3D',mid:'#3A6BD1',light:'#6F93E0'};
const scenes={
 one:[{x:440,s:0.78,body:'PointingUp',face:'Smile',hair:'Afro',skin:S.d,clothes:C.blue}],
 three:[
  {x:235,s:0.54,body:'SweaterDots',face:'Cute',hair:'Hijab',skin:S.b,clothes:C.mid,flip:true},
  {x:800,s:0.54,body:'Paper',face:'Smile',hair:'ShortCurly',facialHair:'Chin',skin:S.a,clothes:C.navy},
  {x:514,s:0.6,body:'ArmsCrossed',face:'CheersNM',hair:'Twists',skin:S.e,clothes:C.blue},
 ],
 five:[
  {x:320,s:0.44,body:'SportyShirt',face:'Calm',hair:'Bun',skin:S.c,clothes:C.light,back:true},
  {x:715,s:0.44,body:'StripedShirt',face:'Smile',hair:'GrayShort',accessory:'GlassRoundThick',skin:S.a,clothes:C.mid,back:true,flip:true},
  {x:165,s:0.5,body:'Dress',face:'CheersNM',hair:'BantuKnots',skin:S.e,clothes:C.blue},
  {x:870,s:0.5,body:'ShirtFilled',face:'Cute',hair:'Long',skin:S.b,clothes:C.navy,flip:true},
  {x:514,s:0.53,body:'PoloSweater',face:'LoveGrin',hair:'CornRows',skin:S.d,clothes:C.blue},
 ],
};
for(const [k,ps] of Object.entries(scenes)){
  const back=ps.filter(p=>p.back).map(p=>place({...p})); // back row: shift up
  const backSvg=back.length?`<g transform="translate(0 -150)">${back.join('')}</g>`:'';
  const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${backSvg}${ps.filter(p=>!p.back).map(place).join('')}</svg>`;
  fs.writeFileSync(`scene_${k}.svg`,svg);
}
