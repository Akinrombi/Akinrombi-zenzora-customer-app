const fs=require('fs');
const path=require('path');
const sharp=require('sharp');
(async()=>{const src=path.join(__dirname,'../assets/app-icon.svg');const out=path.join(__dirname,'../assets');await sharp(src).resize(1024,1024).png().toFile(path.join(out,'icon.png'));await sharp(src).resize(432,432).png().toFile(path.join(out,'adaptive-icon.png'));await sharp(src).resize(512,512).png().toFile(path.join(out,'splash-icon.png'));console.log('Generated Zenzora app icons');})().catch(e=>{console.error(e);process.exit(1);});
