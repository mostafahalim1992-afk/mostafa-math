# تفعيل Google Calendar + Google Meet تلقائياً (دقيقتين — مجاني 100%)

1. افتح **[script.google.com](https://script.google.com)** واضغط **New project**.
2. امسح الكود الموجود والصق محتوى ملف **[Code.gs](Code.gs)**، وغيّر قيمة `WEBHOOK_SECRET` لأي كلمة سر طويلة خاصة بيك.
3. من القائمة الشمال اضغط **`+`** جنب **Services** ← اختار **Google Calendar API** ← اضغط **Add**.
4. اضغط **Deploy → New deployment** ← اختار **Web app**:
   - **Execute as:** `Me`
   - **Who has access:** `Anyone`
   - اضغط **Deploy** ووافق على الصلاحيات.
5. انسخ رابط الـ **Web app URL** و`WEBHOOK_SECRET` وحطهم في **`admin.html` → تبويب `الجدول والمواعيد`** (بيتحفظوا في متصفحك بس ومش بيترفعوا على GitHub).

بعد كده أول ما تضغط **`حفظ اللينك / تأكيد`** على أي حجز أونلاين (وخانة اللينك فاضية)، هيتعمل **Calendar Event + Google Meet Link** أوتوماتيك ويتحفظ في Supabase ويظهر عند الطالب فوراً!
