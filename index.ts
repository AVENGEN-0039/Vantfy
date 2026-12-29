import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders } from '../_shared/cors.ts';
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  try {
    const { question, language = 'sw', location = '', products = [] } = await req.json();
    const apiKey = Deno.env.get('GROQ_API_KEY');
    if (!apiKey) throw new Error('GROQ_API_KEY secret is missing');
    const langName = ({ sw: 'Kiswahili', en: 'English', fr: 'French' } as Record<string,string>)[language] || 'Kiswahili';
    const productList = Array.isArray(products) ? products.slice(0,80) : [];
    const response = await fetch('https://api.groq.com/openai/v1/chat/completions', {
      method:'POST', headers:{'Content-Type':'application/json','Authorization':`Bearer ${apiKey}`},
      body:JSON.stringify({model:'openai/gpt-oss-20b',temperature:0.3,max_tokens:600,messages:[
        {role:'system',content:`You are VANT AI, an assistant for the VANTFY marketplace. Reply in ${langName}. Recommend ONLY listings in the supplied live database list. Never invent products, prices, stock, seller details, delivery availability, distance, or guarantees. If no supplied listing matches, say so and suggest changing location or search terms. VANTFY is not a delivery company: explain that fulfilment is arranged directly with each seller. Current selected area: ${location || 'not selected'}.`},
        {role:'user',content:`Customer request: ${String(question).slice(0,1500)}\nCurrent database listings (JSON): ${JSON.stringify(productList)}`}
      ]})
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.error?.message || 'Groq request failed');
    return new Response(JSON.stringify({reply:data.choices?.[0]?.message?.content || 'No response'}),{headers:{...corsHeaders,'Content-Type':'application/json'}});
  } catch (e) { return new Response(JSON.stringify({error:e.message}),{status:500,headers:{...corsHeaders,'Content-Type':'application/json'}}); }
});
