const {Resvg}=require('@resvg/resvg-js'),fs=require('fs'),path=require('path');
const [dir,scale]=[process.argv[2],parseFloat(process.argv[3]||'1')];
const fonts=fs.readdirSync('fonts').map(f=>path.join(__dirname,'fonts',f));
for(const f of fs.readdirSync(dir).filter(f=>f.endsWith('.svg'))){
  const r=new Resvg(fs.readFileSync(path.join(dir,f)),{fitTo:{mode:'zoom',value:scale},font:{fontFiles:fonts,loadSystemFonts:false,defaultFontFamily:'Prev Text'}});
  fs.writeFileSync(path.join(dir,f.replace('.svg','.png')),r.render().asPng());
}
