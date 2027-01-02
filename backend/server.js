import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { server } from './proxy.js';
const auth = getAuth(initializeApp({projectId:'fitai-b36e1'}));
const app = server(process.env.GEMINI_API_KEY, token => auth.verifyIdToken(token));
delete process.env.GEMINI_API_KEY;
app.listen(8787,'127.0.0.1',()=>console.log('Fit AI listening on 127.0.0.1:8787'));
