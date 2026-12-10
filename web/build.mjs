import {mkdir,copyFile} from 'node:fs/promises';
await mkdir(new URL('./dist/',import.meta.url),{recursive:true});
for(const f of ['index.html','style.css','app.js']) await copyFile(new URL('./src/'+f,import.meta.url),new URL('./dist/'+f,import.meta.url));
