const P='';
const React=require(P+'react'); const {renderToStaticMarkup}=require(P+'react-dom/server');
const Pose=require(P+'react-peeps/lib/peeps/pose').default;
const Head=require(P+'react-peeps/lib/peeps/head').default;
const h=React.createElement;
// One person as an SVG <g> string. clothes = colour used for dark clothes and the body outline.
function peep({body,face,hair,facialHair,accessory,skin,clothes,line='#0E1B3D',hairColor}){
  return renderToStaticMarkup(h('g',null,
    h(Pose,{piece:body,strokeColor:clothes,backgroundColor:skin}),
    h(Head,{hairPiece:hair,facePiece:face,facialHairPiece:facialHair,accessoryPiece:accessory,strokeColor:hairColor||line,backgroundColor:skin})));
}
module.exports={peep};
