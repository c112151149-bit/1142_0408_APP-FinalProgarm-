import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';

// 1. 全域購物車邏輯
class CartProvider {
  static final List<Map<String, String>> items = [];
  static double get totalPrice => items.fold(0, (sum, item) => sum + double.parse(item['price']!));
}

void main() async {
  // 確保 Flutter 綁定初始化，這對於 Firebase 是必須的
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const FlowerShopApp());
}

class FlowerShopApp extends StatelessWidget {
  const FlowerShopApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.pink, useMaterial3: true),
      // 將首頁改為 AuthGate 進行狀態判定
      home: const AuthGate(),
    );
  }
}

// --- 1. 首頁 ---
class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();

}

// --- 歷史訂單頁面 (一般使用者) ---
class UserOrdersPage extends StatelessWidget {
  const UserOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('請先登入')));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('我的歷史訂單')),
      body: StreamBuilder<QuerySnapshot>(
        // 條件：只抓取 userId 等於當前使用者的訂單
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('userId', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('發生錯誤: ${snapshot.error}'));
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.pink));
          }

          var docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('您還沒有下過訂單喔！', style: TextStyle(fontSize: 16)));
          }

          // 在本地端將訂單由新到舊排序 (避免 Firebase 複合索引報錯)
          docs.sort((a, b) {
            final timeA = (a.data() as Map<String, dynamic>)['orderDate'] as Timestamp?;
            final timeB = (b.data() as Map<String, dynamic>)['orderDate'] as Timestamp?;
            if (timeA == null || timeB == null) return 0;
            return timeB.compareTo(timeA);
          });

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final totalPrice = data['totalPrice'] ?? 0;
              final items = data['items'] as List<dynamic>? ?? [];
              String itemsString = items.map((item) => item['name']).join(', ');

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const Icon(Icons.check_circle, color: Colors.green, size: 36),
                  title: Text('訂單金額: \$$totalPrice', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('花卉內容: $itemsString'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
class _HomePageState extends State<HomePage> {
  void refresh() => setState(() {}); // 用於從子頁面返回時刷新購物車數量

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('花漾生活'),
        actions: [
          // 1. 新增：歷史訂單按鈕
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: '歷史訂單',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const UserOrdersPage())),
          ),
          // 2. 原本的購物車按鈕
          IconButton(
            icon: Badge(
              label: Text('${CartProvider.items.length}'),
              child: const Icon(Icons.shopping_cart),
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CartPage())).then((_) => refresh()),
          ),
          // 3. 新增：登出按鈕
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: '登出',
            onPressed: () => FirebaseAuth.instance.signOut(),
          )
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          _buildCategory(context, '客製化花束', Icons.local_florist, Colors.pink[50]!, CustomFlowerPage()),
          _buildCategory(context, '多肉植物', Icons.grass, Colors.green[50]!, ProductListPage(title: '多肉植物')),
          _buildCategory(context, '精選盆栽', Icons.wb_sunny, Colors.orange[50]!, ProductListPage(title: '精選盆栽')),
        ],
      ),
    );
  }

  Widget _buildCategory(BuildContext context, String title, IconData icon, Color color, Widget nextStep) {
    return Card(
      color: color,
      margin: EdgeInsets.only(bottom: 16),
      child: ListTile(
        leading: Icon(icon, size: 40),
        title: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        trailing: Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => nextStep)).then((_) => refresh()),
      ),
    );
  }
}

// --- 2. 客製化花束頁 ---
class CustomFlowerPage extends StatefulWidget {
  @override
  _CustomFlowerPageState createState() => _CustomFlowerPageState();
}

class _CustomFlowerPageState extends State<CustomFlowerPage> {
  // 1. 擴充花材清單，加入圖片與價格
  final List<Map<String, dynamic>> flowerMaterials = [
    {'name': '紅玫瑰', 'price': 50, 'img': 'https://th.bing.com/th/id/OIP.BEbng2QDFeAg82IFycmL2QHaEK?w=302&h=180&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
    {'name': '向日葵', 'price': 40, 'img': 'https://images.unsplash.com/photo-1597848212624-a19eb35e2651?w=200'},
    {'name': '粉鬱金香', 'price': 60, 'img': 'https://th.bing.com/th/id/OIP.mahZkEhfbi5uUrCEC5sEzQHaE8?w=266&h=180&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
    {'name': '滿天星', 'price': 30, 'img': 'https://images.unsplash.com/photo-1508784411316-02b8cd4d3a3a?w=200'},
    {'name': '尤加利葉', 'price': 25, 'img': 'https://th.bing.com/th/id/OIP.KCqrcMTwjDjkvXpCZNlCFQHaHg?w=196&h=197&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
    {'name': '繡球花', 'price': 80, 'img': 'https://th.bing.com/th/id/OIP.s654sKdckjLNkhse6kNojgHaE7?w=267&h=180&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
    {'name': '白百合', 'price': 70, 'img': 'https://images.unsplash.com/photo-1519378058457-4c29a0a2efac?w=200'},
    {'name': '洋桔梗', 'price': 45, 'img': 'https://images.agriharvest.tw/wp-content/uploads/2020/01/%E6%B5%B7%E4%B9%8B%E6%B3%A2_2.jpg'},
  ];

  // 紀錄被選中的花材
  final Set<int> _selectedIndices = {};

  // 計算總價
  double get _currentTotal {
    return _selectedIndices.fold(0, (sum, index) => sum + flowerMaterials[index]['price']);
  }

  void _confirmSelection() {
    if (_selectedIndices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('請至少選擇一種花材')));
      return;
    }

    List<String> selectedNames = _selectedIndices.map((i) => flowerMaterials[i]['name'] as String).toList();

    // 加入全域購物車
    CartProvider.items.add({
      'name': '客製花束(${selectedNames.join(", ")})',
      'price': _currentTotal.toString(),
    });

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('挑選花材自訂花束')),
      body: Column(
        children: [
          // 頂部狀態列
          Container(
            padding: EdgeInsets.all(16),
            color: Colors.pink[50],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('已選 ${_selectedIndices.length} 種花材', style: TextStyle(fontSize: 16)),
                Text('預計金額: \$${_currentTotal.toInt()}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.pink)),
              ],
            ),
          ),
          // 花材網格列表
          Expanded(
            child: GridView.builder(
              padding: EdgeInsets.all(12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.85,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: flowerMaterials.length,
              itemBuilder: (context, index) {
                final item = flowerMaterials[index];
                final isSelected = _selectedIndices.contains(index);

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isSelected) _selectedIndices.remove(index);
                      else _selectedIndices.add(index);
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSelected ? Colors.pink : Colors.grey[300]!, width: 2),
                      color: isSelected ? Colors.pink[50] : Colors.white,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                            child: CachedNetworkImage(
                              imageUrl: item['img'],
                              fit: BoxFit.cover,
                              placeholder: (context, url) => const Center(
                                child: CircularProgressIndicator(color: Colors.pink),
                              ),
                              errorWidget: (context, url, error) => const Icon(Icons.error, color: Colors.grey),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Column(
                            children: [
                              Text(item['name'], style: TextStyle(fontWeight: FontWeight.bold)),
                              Text('\$${item['price']} / 枝', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                            ],
                          ),
                        ),
                        if (isSelected) Icon(Icons.check_circle, color: Colors.pink, size: 24),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // 確認按鈕
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: _confirmSelection,
              child: Text('完成自訂並加入購物車'),
              style: ElevatedButton.styleFrom(
                minimumSize: Size(double.infinity, 55),
                backgroundColor: Colors.pink,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- 3. 多肉 & 盆栽列表 ---
class ProductListPage extends StatelessWidget {
  final String title;
  ProductListPage({required this.title});

  // 根據傳入的標題（多肉或盆栽）切換不同的商品資料
  List<Map<String, String>> get products {
    if (title == '多肉植物') {
      return [
        {'name': '月兔耳', 'price': '150', 'img': 'https://images.unsplash.com/photo-1509423350716-97f9360b4e09?w=300'},
        {'name': '乙女心', 'price': '120', 'img': 'https://images.unsplash.com/photo-1459411552884-841db9b3cc2a?w=300'},
        {'name': '熊童子', 'price': '250', 'img': 'https://images.unsplash.com/photo-1509587584298-0f3b3a3a1797?w=300'},
        {'name': '石頭玉', 'price': '300', 'img': 'https://images.unsplash.com/photo-1520302723644-46526f5a7c2a?w=300'},
        {'name': '姬朧月', 'price': '100', 'img': 'https://images.unsplash.com/photo-1463936575829-25148e1db1b8?w=300'},
        {'name': '多肉拼盤', 'price': '580', 'img': 'https://images.unsplash.com/photo-1521503862198-2ae9a997bbc9?w=300'},
      ];
    } else {
      // 盆栽資料
      return [
        {'name': '天堂鳥', 'price': '1200', 'img': 'https://images.unsplash.com/photo-1512428813834-c702c7702b78?w=300'},
        {'name': '虎尾蘭', 'price': '450', 'img': 'https://images.unsplash.com/photo-1596547609652-9cf5d8d76921?w=300'},
        {'name': '龜背竹', 'price': '850', 'img': 'https://images.unsplash.com/photo-1614594975525-e45190c55d0b?w=300'},
        {'name': '琴葉榕', 'price': '1500', 'img': 'https://th.bing.com/th/id/OIP.CsIqQjFDv0bM-FKaQNlixQHaHa?w=213&h=213&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
        {'name': '黃金葛', 'price': '350', 'img': 'https://th.bing.com/th/id/OIP.n8DsDEDgIpt0Sfo7dDAA4wHaFH?w=264&h=182&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
        {'name': '尤加利大盆栽', 'price': '2200', 'img': 'https://th.bing.com/th/id/OIP.zIAa3kG9b5nrHdrGnwj2KQHaHa?w=177&h=193&c=7&r=0&o=7&dpr=1.3&pid=1.7&rm=3'},
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(title: Text(title)),
      body: GridView.builder(
        padding: EdgeInsets.all(12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.72, // 調整比例讓圖片與文字更平衡
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: products.length,
        itemBuilder: (context, i) {
          final item = products[i];
          return Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 圖片區域
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
                    child: CachedNetworkImage(
                    imageUrl: item['img']!,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Colors.lightGreen),
                    ),
                    errorWidget: (context, url, error) => const Icon(Icons.image_not_supported, color: Colors.grey),
                    ),
                  ),
                ),
                // 文字內容區域
                Padding(
                  padding: EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item['name']!,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4),
                      Text('\$${item['price']}',
                          style: TextStyle(color: Colors.green[700], fontSize: 14, fontWeight: FontWeight.w600)
                      ),
                      SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            CartProvider.items.add(item);
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('已加入購物車: ${item['name']}'),
                                  duration: Duration(milliseconds: 800),
                                  behavior: SnackBarBehavior.floating,
                                )
                            );
                          },
                          child: Text('加入購物車'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// --- 4. 購物車結帳頁 ---
class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的購物車')),
      body: Column(
        children: [
          Expanded(
            child: CartProvider.items.isEmpty
                ? const Center(child: Text('購物車是空的'))
                : ListView.builder(
              itemCount: CartProvider.items.length,
              itemBuilder: (context, i) {
                final item = CartProvider.items[i];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ListTile(
                    leading: const Icon(Icons.shopping_cart, color: Colors.pink),
                    title: Text(item['name']!),
                    subtitle: Text('\$${item['price']}', style: const TextStyle(color: Colors.red)),
                    // --- 明確的刪除鍵 ---
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red, size: 30),
                      onPressed: () {
                        setState(() {
                          CartProvider.items.removeAt(i);
                        });
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          // 底部結帳區... (同前一份代碼)
          _buildCheckoutSection(),
        ],
      ),
    );
  }

  Widget _buildCheckoutSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      color: Colors.white,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('總計:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Text('\$${CartProvider.totalPrice.toInt()}', style: const TextStyle(fontSize: 24, color: Colors.red)),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => _finishOrder(),
            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.pink),
            child: const Text('確認結帳', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }


  Future<void> _finishOrder() async {
      // 1. 檢查購物車是否為空
      if (CartProvider.items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('購物車是空的，請先挑選花卉！')),
        );
        return;
      }

      // 取得當前登入的使用者
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('請先登入才能結帳！')),
        );
        return;
      }

      // 顯示讀取中的 Loading 提示
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator(color: Colors.pink)),
      );

      try {
        // 2. 將訂單資料寫入 Firestore
        await FirebaseFirestore.instance.collection('orders').add({
          'userId': user.uid,
          'userEmail': user.email,
          'items': CartProvider.items, // 直接儲存購物車清單
          'totalPrice': CartProvider.totalPrice,
          'orderDate': FieldValue.serverTimestamp(), // 取得伺服器端時間
          'status': '處理中',
        });

        // 關閉 Loading 提示
        Navigator.of(context).pop();

        // 3. 彈出成功對話框
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (sContext) => AlertDialog(
            title: const Text('🎉 訂購成功'),
            content: const Text('我們已收到您的訂單，將盡快為您準備！'),
            actions: [
              TextButton(
                onPressed: () {
                  // 點擊按鈕後執行：清空資料、關閉彈窗、返回首頁
                  setState(() {
                    CartProvider.items.clear();
                  });
                  Navigator.of(sContext).pop(); // 關閉對話框
                  Navigator.of(context).pop();   // 返回首頁
                },
                child: const Text('回到首頁'),
              ),
            ],
          ),
        );
      } catch (e) {
        // 關閉 Loading 提示並顯示錯誤
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('訂單建立失敗: $e')),
        );
      }
    }
  }

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 使用者已登入
        if (snapshot.hasData) {
          final user = snapshot.data!;

          // 判斷是否為店長專用帳號 (你可以隨意修改這個 Email)
          if (user.email == 'admin@flower.com') {
            return const AdminPage(); // 導向店長後台
          }

          // 一般使用者導向首頁
          return HomePage();
        }
        // 使用者未登入，顯示登入頁
        return const LoginPage();
      },
    );
  }
}

// --- 簡易會員登入/註冊頁 ---
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _signIn() async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
    } catch (e) {
      // 簡單的錯誤處理：如果帳號不存在就自動註冊 (僅作範例，實務上建議分開)
      try {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );
      } catch (signUpError) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('登入/註冊失敗: $signUpError')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('歡迎來到花漾生活')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: '電子郵件', border: OutlineInputBorder()),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: '密碼', border: OutlineInputBorder()),
              obscureText: true,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _signIn,
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.pink),
              child: const Text('登入 / 註冊', style: TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
// --- 5. 店長專屬後台頁面 ---
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('店長後台 - 訂單管理'),
        backgroundColor: Colors.deepPurple, // 用紫色區分這是後台
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
            tooltip: '登出',
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        // 依照訂單時間由新到舊排序
        stream: FirebaseFirestore.instance
            .collection('orders')
            .orderBy('orderDate', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('發生錯誤: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.deepPurple));
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('目前還沒有任何訂單喔！', style: TextStyle(fontSize: 18)));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              // 取得單筆訂單的資料
              final data = docs[index].data() as Map<String, dynamic>;
              final userEmail = data['userEmail'] ?? '未知用戶';
              final totalPrice = data['totalPrice'] ?? 0;
              final items = data['items'] as List<dynamic>? ?? [];

              // 將購物車內容組合成長字串，方便顯示
              String itemsString = items.map((item) => item['name']).join(', ');

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                elevation: 3,
                // 修改 AdminPage 內的 ListTile
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.deepPurple,
                    child: Icon(Icons.receipt_long, color: Colors.white),
                  ),
                  title: Text(
                      '訂購人: $userEmail',
                      style: const TextStyle(fontWeight: FontWeight.bold)
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text('花卉內容: $itemsString\n總金額: \$$totalPrice'),
                  ),
                  isThreeLine: true,
                  // --- 新增：紅色 X 刪除按鈕 ---
                  trailing: IconButton(
                    icon: const Icon(Icons.close, color: Colors.red, size: 32),
                    onPressed: () async {
                      // 彈出確認視窗防誤觸
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('刪除訂單'),
                          content: const Text('確定要刪除這筆訂單嗎？刪除後無法恢復。'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
                            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('確定刪除', style: TextStyle(color: Colors.red))),
                          ],
                        ),
                      );

                      // 如果店長按下確定，則執行 Firestore 刪除
                      if (confirm == true) {
                        await FirebaseFirestore.instance.collection('orders').doc(docs[index].id).delete();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('訂單已刪除')));
                        }
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}