
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const g=Color(0xFF167A52), pale=Color(0xFFEAF5EF), ink=Color(0xFF17372A);
const cats=['المنزل','أدوات المطبخ','التنظيم','التنظيف'];
String migrateCategory(dynamic value){final old=(value??'').toString();if(cats.contains(old))return old;switch(old){case 'مناديل مطبخ':case 'أطباق فويل':return 'أدوات المطبخ';case 'مناديل تواليت':case 'أكياس قمامة':return 'التنظيف';case 'شنط وأكياس':case 'أكياس ثلاجة':return 'التنظيم';default:return 'المنزل';}}
String hash(String s)=>sha256.convert(utf8.encode(s)).toString();
void main()async{WidgetsFlutterBinding.ensureInitialized();runApp(const Homely());}
class Homely extends StatefulWidget{const Homely({super.key});@override State<Homely> createState()=>_HomelyState();}
class _HomelyState extends State<Homely>{
 SharedPreferences? db;bool loaded=false;String? ownerHash,role,email;int tab=0;
 List<Map<String,dynamic>> products=[],orders=[],users=[];Map<String,int> cart={};Set<String> fav={};
 @override void initState(){super.initState();load();}
 List<Map<String,dynamic>> read(String k)=>(jsonDecode(db!.getString(k)??'[]') as List).map((e)=>Map<String,dynamic>.from(e)).toList();
 Future<void> load()async{db=await SharedPreferences.getInstance();ownerHash=db!.getString('owner');
 products=read('products');for(final p in products){p['category']=migrateCategory(p['category']);}orders=read('orders');users=read('users');
 cart=Map<String,int>.from((jsonDecode(db!.getString('cart')??'{}') as Map).map((k,v)=>MapEntry(k,(v as num).toInt())));
 fav=(db!.getStringList('fav')??[]).toSet();setState(()=>loaded=true);}
 Future<void> save()async{await db!.setString('products',jsonEncode(products));await db!.setString('orders',jsonEncode(orders));await db!.setString('users',jsonEncode(users));await db!.setString('cart',jsonEncode(cart));await db!.setStringList('fav',fav.toList());}
 int get total=>cart.entries.fold(0,(s,e){final p=products.firstWhere((x)=>x['id']==e.key,orElse:()=>{});return s+((p['price'] as num? ?? 0).toInt()*e.value);});
 void msg(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
 Future<String?> imageCopy(XFile f)async{try{final d=await getApplicationDocumentsDirectory();final dir=Directory('${d.path}/homely_images');await dir.create(recursive:true);final path='${dir.path}/${DateTime.now().microsecondsSinceEpoch}_${f.name.replaceAll(RegExp(r"[^a-zA-Z0-9.]"),"_")}';return (await File(f.path).copy(path)).path;}catch(_){return null;}}
 @override Widget build(BuildContext context){
 if(!loaded)return const MaterialApp(home:Scaffold(body:Center(child:CircularProgressIndicator())));
 return MaterialApp(debugShowCheckedModeBanner:false,title:'HOMELY',theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:g),scaffoldBackgroundColor:const Color(0xFFF7FAF8)),
 builder:(c,w)=>Directionality(textDirection:TextDirection.rtl,child:w!),
 home:ownerHash==null?Setup(done:(p)async{ownerHash=hash(p);await db!.setString('owner',ownerHash!);setState((){});}):
 role==null?Login(login:login,register:register):Shell(app:this));
 }
 Future<bool> login(String e,String p,bool admin)async{
 if(admin){if(hash(p)!=ownerHash)return false;setState(()=>{role='owner',email='المالك'});return true;}
 if(!users.any((u)=>u['email']==e.toLowerCase()&&u['pass']==hash(p)))return false;
 setState(()=>{role='customer',email=e.toLowerCase()});return true;
 }
 Future<bool> register(String n,String e,String p)async{
 if(users.any((u)=>u['email']==e.toLowerCase()))return false;
 users.add({'name':n,'email':e.toLowerCase(),'pass':hash(p)});await save();setState(()=>{role='customer',email=e.toLowerCase()});return true;
 }
 Future<void> put(Map<String,dynamic> p)async{final i=products.indexWhere((x)=>x['id']==p['id']);if(i<0)products.add(p);else products[i]=p;await save();setState((){});}
 Future<void> remove(String id)async{products.removeWhere((p)=>p['id']==id);cart.remove(id);fav.remove(id);await save();setState((){});}
 Future<void> add(String id)async{final p=products.firstWhere((x)=>x['id']==id);if((p['stock'] as num)<= (cart[id]??0)){msg('الكمية غير متاحة');return;}setState(()=>cart[id]=(cart[id]??0)+1);await save();}
 Future<void> change(String id,int d)async{final p=products.firstWhere((x)=>x['id']==id);final n=(cart[id]??0)+d;if(n>(p['stock'] as num)){msg('المخزون غير كافٍ');return;}setState(()=>n<=0?cart.remove(id):cart[id]=n);await save();}
 Future<void> place(String n,String phone,String addr)async{
 final order={'id':'HM${DateTime.now().millisecondsSinceEpoch}','email':email,'name':n,'phone':phone,'address':addr,'total':total,'status':'جديد','date':DateTime.now().toIso8601String(),'items':cart.entries.map((e)=>{'id':e.key,'qty':e.value}).toList()};
 for(final e in cart.entries){final p=products.firstWhere((x)=>x['id']==e.key);p['stock']=(p['stock'] as num)-e.value;}
 orders.insert(0,order);cart.clear();await save();setState(()=>tab=role=='owner'?3:2);msg('تم حفظ الطلب محليًا');
 }
}
class Setup extends StatefulWidget{final Future<void> Function(String) done;const Setup({required this.done});@override State<Setup> createState()=>_SetupState();}
class _SetupState extends State<Setup>{final a=TextEditingController(),b=TextEditingController();@override Widget build(BuildContext c)=>Scaffold(body:Center(child:Card(margin:const EdgeInsets.all(22),child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[const Logo(),const Text('إنشاء كلمة مرور المالك',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),TextField(controller:a,obscureText:true,decoration:const InputDecoration(labelText:'كلمة المرور (8 أحرف على الأقل)')),TextField(controller:b,obscureText:true,decoration:const InputDecoration(labelText:'تأكيد كلمة المرور')),const SizedBox(height:15),FilledButton(onPressed:(){if(a.text.length<8||a.text!=b.text){ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('تأكد من كلمة المرور وتطابقها')));return;}widget.done(a.text);},child:const Text('حفظ'))])))));}
class Login extends StatefulWidget{final Future<bool> Function(String,String,bool) login;final Future<bool> Function(String,String,String) register;const Login({required this.login,required this.register});@override State<Login> createState()=>_LoginState();}
class _LoginState extends State<Login>{final n=TextEditingController(),e=TextEditingController(),p=TextEditingController();bool reg=false,admin=false,busy=false;@override Widget build(BuildContext c)=>Scaffold(body:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:430),child:Card(child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[const Logo(),Text(admin?'دخول المالك':reg?'إنشاء حساب':'تسجيل الدخول',style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)),if(reg&&!admin)TextField(controller:n,decoration:const InputDecoration(labelText:'الاسم')),if(!admin)TextField(controller:e,decoration:const InputDecoration(labelText:'البريد الإلكتروني')),TextField(controller:p,obscureText:true,decoration:const InputDecoration(labelText:'كلمة المرور')),const SizedBox(height:14),FilledButton(onPressed:busy?null:()async{setState(()=>busy=true);final ok=admin?await widget.login('',p.text,true):reg?await widget.register(n.text,e.text,p.text):await widget.login(e.text,p.text,false);if(mounted){setState(()=>busy=false);if(!ok)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:Text('تعذر الدخول أو إنشاء الحساب. تحقق من البيانات.')));}},child:Text(busy?'...':admin?'دخول المالك':reg?'إنشاء الحساب':'دخول')),TextButton(onPressed:()=>setState(()=>{admin=false,reg=!reg}),child:Text(reg?'لديك حساب؟ دخول':'إنشاء حساب عميل')),TextButton(onPressed:()=>setState(()=>{admin=!admin,reg=false}),child:Text(admin?'دخول العملاء':'دخول المالك')),if(!admin)const Text('تسجيل Google والحسابات السحابية يتطلب ربط Firebase لاحقًا.',style:TextStyle(fontSize:11,color:Colors.black54))])))))));}
class Logo extends StatelessWidget{const Logo({super.key});@override Widget build(BuildContext c)=>Column(children:[Container(width:65,height:65,decoration:BoxDecoration(color:pale,borderRadius:BorderRadius.circular(20)),child:const Icon(Icons.shopping_basket,color:g,size:38)),const Text('HOMELY',style:TextStyle(color:g,fontSize:27,fontWeight:FontWeight.w900,letterSpacing:2)),const Text('كل احتياجات بيتك في مكان واحد')]);}
class Shell extends StatelessWidget{final _HomelyState app;const Shell({required this.app});@override Widget build(BuildContext c){final admin=app.role=='owner';final pages=admin?[Catalog(a:app,admin:true),Manage(a:app),Cart(a:app),Orders(a:app,admin:true),Account(a:app)]:[Catalog(a:app,admin:false),Favorites(a:app),Cart(a:app),Orders(a:app,admin:false),Account(a:app)];final labels=admin?['المتجر','المنتجات','السلة','الطلبات','حسابي']:['الرئيسية','المفضلة','السلة','طلباتي','حسابي'];final icons=admin?[Icons.store,Icons.inventory,Icons.shopping_cart,Icons.receipt,Icons.person]:[Icons.home,Icons.favorite_border,Icons.shopping_cart,Icons.receipt,Icons.person];return Scaffold(appBar:AppBar(title:const Text('HOMELY',style:TextStyle(fontWeight:FontWeight.w900,color:ink)),actions:[IconButton(onPressed:()=>app.setState(()=>{app.role=null,app.email=null,app.cart.clear(),app.tab=0}),icon:const Icon(Icons.logout))]),body:IndexedStack(index:app.tab,children:pages),bottomNavigationBar:NavigationBar(selectedIndex:app.tab,onDestinationSelected:(i)=>app.setState(()=>app.tab=i),destinations:List.generate(5,(i)=>NavigationDestination(icon:Icon(icons[i]),label:labels[i]))));}}
class Catalog extends StatefulWidget{final _HomelyState a;final bool admin;const Catalog({required this.a,required this.admin});@override State<Catalog> createState()=>_CatalogState();}
class _CatalogState extends State<Catalog>{String cat='الكل',q='';@override Widget build(BuildContext c){final list=widget.a.products.where((p)=>(cat=='الكل'||p['category']==cat)&&('${p['name']} ${p['category']}'.contains(q))).toList();return ListView(padding:const EdgeInsets.all(14),children:[Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF176F4C),Color(0xFF3B9C70)])),child:const Text('كل احتياجات بيتك\nبسهولة مع HOMELY',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w900))),const SizedBox(height:12),TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث عن منتج',filled:true,border:OutlineInputBorder()),onChanged:(v)=>setState(()=>q=v)),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:['الكل',...cats].map((x){final icon=x=='المنزل'?Icons.home_outlined:x=='أدوات المطبخ'?Icons.kitchen_outlined:x=='التنظيم'?Icons.inventory_2_outlined:x=='التنظيف'?Icons.cleaning_services_outlined:Icons.apps;return Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(avatar:Icon(icon,size:18,color:cat==x?Colors.white:g),label:Text(x),selected:cat==x,selectedColor:g,labelStyle:TextStyle(color:cat==x?Colors.white:ink,fontWeight:FontWeight.w600),onSelected:(_)=>setState(()=>cat=x)));}).toList())),if(list.isEmpty)Padding(padding:const EdgeInsets.all(35),child:Text(widget.admin?'أضف منتجات من تبويب المنتجات':'لا توجد منتجات متاحة حاليًا')),GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:list.length,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:.68,crossAxisSpacing:9,mainAxisSpacing:9),itemBuilder:(c,i)=>ProductCard(a:widget.a,p:list[i],admin:widget.admin))]);}}
class ProductCard extends StatelessWidget{final _HomelyState a;final Map<String,dynamic> p;final bool admin;const ProductCard({required this.a,required this.p,required this.admin});@override Widget build(BuildContext c){final path=p['image'] as String?;return Card(clipBehavior:Clip.antiAlias,color:Colors.white,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Expanded(child:path!=null&&File(path).existsSync()?Image.file(File(path),fit:BoxFit.cover):const ColoredBox(color:pale,child:Center(child:Icon(Icons.inventory_2,color:g,size:45)))),Padding(padding:const EdgeInsets.all(8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p['name'],maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold)),Text(p['category'],style:const TextStyle(fontSize:11,color:Colors.black54)),Text('${p['price']} جنيه',style:const TextStyle(color:g,fontWeight:FontWeight.bold)),Text('المتاح ${p['stock']}',style:const TextStyle(fontSize:11)),FilledButton(onPressed:admin?null:()=>a.add(p['id']),child:const Text('أضف للسلة'))]))]));}}
class Manage extends StatelessWidget {
  final _HomelyState a;
  const Manage({required this.a});

  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: Colors.transparent,
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor: g,
      foregroundColor: Colors.white,
      onPressed: () => edit(c),
      icon: const Icon(Icons.add),
      label: const Text('إضافة منتج'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('إدارة المنتجات والمخزون',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        if (a.products.isEmpty)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Text('لم تضف منتجات بعد'),
          ),
        ...a.products.map((p) => Card(
          color: Colors.white,
          child: ListTile(
            title: Text(p['name'].toString()),
            subtitle: Text('${p['price']} جنيه • الكمية ${p['stock']}'),
            trailing: PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'e') edit(c, p);
                if (v == 'd') a.remove(p['id'].toString());
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'e', child: Text('تعديل')),
                PopupMenuItem(value: 'd', child: Text('حذف')),
              ],
            ),
          ),
        )),
      ],
    ),
  );

  Future<void> edit(BuildContext c, [Map<String, dynamic>? old]) async {
    final n = TextEditingController(
      text: old == null ? '' : (old['name'] ?? '').toString(),
    );
    final pr = TextEditingController(
      text: old == null ? '' : (old['price'] ?? '').toString(),
    );
    final st = TextEditingController(
      text: old == null ? '' : (old['stock'] ?? '').toString(),
    );
    final de = TextEditingController(
      text: old == null ? '' : (old['description'] ?? '').toString(),
    );
    String cat = old == null ? cats.first : migrateCategory(old['category']);
    String? img = old == null ? null : old['image'] as String?;

    await showDialog<void>(
      context: c,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(old == null ? 'إضافة منتج' : 'تعديل منتج'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () async {
                      final f = await ImagePicker().pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 82,
                        maxWidth: 1400,
                      );
                      if (f != null) {
                        final d = await getApplicationDocumentsDirectory();
                        final dir = Directory('${d.path}/homely_images');
                        await dir.create(recursive: true);
                        final dest =
                            '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
                        img = (await File(f.path).copy(dest)).path;
                        setDialogState(() {});
                      }
                    },
                    child: Container(
                      height: 110,
                      width: double.infinity,
                      color: pale,
                      child: img != null && File(img!).existsSync()
                          ? Image.file(File(img!), fit: BoxFit.contain)
                          : const Icon(Icons.add_a_photo, color: g, size: 38),
                    ),
                  ),
                  TextField(
                    controller: n,
                    decoration: const InputDecoration(labelText: 'اسم المنتج'),
                  ),
                  DropdownButtonFormField<String>(
                    value: cat,
                    decoration: const InputDecoration(labelText: 'القسم'),
                    items: cats.map((x) =>
                      DropdownMenuItem<String>(value: x, child: Text(x))
                    ).toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => cat = v);
                    },
                  ),
                  TextField(
                    controller: pr,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'السعر بالجنيه'),
                  ),
                  TextField(
                    controller: st,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الكمية'),
                  ),
                  TextField(
                    controller: de,
                    decoration: const InputDecoration(labelText: 'الوصف'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                final price = int.tryParse(pr.text);
                final stock = int.tryParse(st.text);
                if (n.text.trim().isEmpty ||
                    price == null || stock == null ||
                    price < 0 || stock < 0) {
                  ScaffoldMessenger.of(c).showSnackBar(
                    const SnackBar(content: Text('أدخل بيانات صحيحة')),
                  );
                  return;
                }
                await a.put({
                  'id': old == null
                      ? DateTime.now().microsecondsSinceEpoch.toString()
                      : old['id'].toString(),
                  'name': n.text.trim(),
                  'category': cat,
                  'price': price,
                  'stock': stock,
                  'description': de.text,
                  'image': img,
                });
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    n.dispose();
    pr.dispose();
    st.dispose();
    de.dispose();
  }
}
class Favorites extends StatelessWidget{final _HomelyState a;const Favorites({required this.a});@override Widget build(BuildContext c){final l=a.products.where((p)=>a.fav.contains(p['id'])).toList();return ListView(padding:const EdgeInsets.all(15),children:[const Text('المفضلة',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),if(l.isEmpty)const Text('لا توجد منتجات مفضلة'),...l.map((p)=>ListTile(title:Text(p['name']),subtitle:Text('${p['price']} جنيه'),trailing:IconButton(onPressed:()=>a.add(p['id']),icon:const Icon(Icons.add_shopping_cart))))]);}}
class Cart extends StatelessWidget{final _HomelyState a;const Cart({required this.a});@override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(15),children:[const Text('سلة المشتريات',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),if(a.cart.isEmpty)const Text('السلة فارغة'),...a.cart.entries.map((e){final p=a.products.firstWhere((x)=>x['id']==e.key);return ListTile(title:Text(p['name']),subtitle:Text('${p['price']} جنيه'),trailing:Wrap(children:[IconButton(onPressed:()=>a.change(e.key,-1),icon:const Icon(Icons.remove)),Text('${e.value}'),IconButton(onPressed:()=>a.change(e.key,1),icon:const Icon(Icons.add))]));}),if(a.cart.isNotEmpty)...[Text('الإجمالي: ${a.total} جنيه',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:g)),FilledButton(onPressed:()=>checkout(c),child:const Text('إتمام الطلب'))]]);Future<void> checkout(BuildContext c)async{final n=TextEditingController(),ph=TextEditingController(),ad=TextEditingController();final k=GlobalKey<FormState>();final ok=await showDialog<bool>(context:c,builder:(x)=>AlertDialog(title:const Text('بيانات التوصيل'),content:Form(key:k,child:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(controller:n,decoration:const InputDecoration(labelText:'الاسم'),validator:(v)=>v==null||v.isEmpty?'مطلوب':null),TextFormField(controller:ph,decoration:const InputDecoration(labelText:'الهاتف'),validator:(v)=>v==null||v.length<8?'رقم غير صحيح':null),TextFormField(controller:ad,decoration:const InputDecoration(labelText:'العنوان'),validator:(v)=>v==null||v.isEmpty?'مطلوب':null)])),actions:[TextButton(onPressed:()=>Navigator.pop(x,false),child:const Text('إلغاء')),FilledButton(onPressed:(){if(k.currentState!.validate())Navigator.pop(x,true);},child:const Text('تأكيد'))]));if(ok==true)await a.place(n.text,ph.text,ad.text);}}
class Orders extends StatelessWidget{final _HomelyState a;final bool admin;const Orders({required this.a,required this.admin});@override Widget build(BuildContext c){final l=admin?a.orders:a.orders.where((o)=>o['email']==a.email).toList();return ListView(padding:const EdgeInsets.all(14),children:[Text(admin?'إدارة الطلبات':'طلباتي',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),if(l.isEmpty)const Text('لا توجد طلبات'),...l.map((o)=>Card(child:ExpansionTile(title:Text(o['id']),subtitle:Text('${o['total']} جنيه • ${o['status']}'),children:[ListTile(title:Text(o['name']),subtitle:Text('${o['phone']} • ${o['address']}')),if(admin)DropdownButton<String>(value:o['status'],items:['جديد','قيد التجهيز','خرج للتوصيل','تم التسليم','ملغي'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)async{if(v!=null){o['status']=v;await a.save();a.setState((){});}})])))]);}}
class Account extends StatelessWidget{final _HomelyState a;const Account({required this.a});@override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(20),children:[const Logo(),ListTile(title:Text(a.email??''),subtitle:Text(a.role=='owner'?'المالك':'عميل')),if(a.role=='owner')ListTile(title:const Text('عدد المنتجات'),trailing:Text('${a.products.length}')),if(a.role=='owner')ListTile(title:const Text('عدد الطلبات'),trailing:Text('${a.orders.length}')),const Text('النسخة الحالية تحفظ البيانات محليًا فقط. الربط السحابي مطلوب لتشغيل المتجر بين أجهزة مختلفة.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54))]);}
