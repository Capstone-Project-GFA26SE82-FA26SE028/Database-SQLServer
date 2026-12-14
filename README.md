# Database-SQLServer

## Nhật ký SQL/ERD — Billing, 2026-10-27

Đồng bộ `BillingDb.sql` với chức năng quản lý quầy và lập/tra cứu hóa đơn của backend.

| Bảng | Thay đổi | Default | Khóa và quan hệ |
| --- | --- | --- | --- |
| CashRegister | Thêm `RestaurantId uniqueidentifier NOT NULL` | Không có | Restaurant 1–n CashRegister là quan hệ logic; không tạo FK xuyên database |
| Bill | Thêm `RestaurantId uniqueidentifier NOT NULL` | Không có | Restaurant 1–n Bill là quan hệ logic; không tạo FK xuyên database |
| BillLine | Đổi `CogsSnapshot decimal(18,2) NOT NULL` thành `decimal(18,2) NULL` | Không có | Không thay đổi PK/FK hoặc dây nối ERD |

Không thêm bảng, UNIQUE, CHECK hoặc index. `OriginalTableRef` đã tồn tại, không thêm cột này. Giá vốn chưa xác định được lưu NULL, không coi là 0.

Đã kiểm thử phần CREATE TABLE trên SQL Server trong database tạm riêng: đủ 22 bảng, đúng ba định nghĩa cột và không có FK cho RestaurantId. Không chạy phần DROP DATABASE của file lên database đang sử dụng.

`BillingDb.sql` vẫn là script khởi tạo lại database và có lệnh xóa dữ liệu ở đầu file. Với database đang có dữ liệu, dùng các script nâng cấp `BillingCashRegisterRestaurant.sql` và `BillingBillRestaurant.sql` trong thư mục `docker/sql/upgrades` của repo backend. Bill/quầy cũ chưa có ánh xạ chi nhánh phải được xử lý rõ ràng; không tự gán một chi nhánh mặc định.

## Nhật ký SQL/ERD — Checkout, 2026-10-28

Bổ sung đúng hai bảng mới để giữ lượt checkout và chặn gọi thêm món theo toàn bộ phiên bàn. Không sửa cột, dữ liệu hoặc ràng buộc của bảng cũ.

| Database/bảng mới | Cột | Kiểu dữ liệu | NULL | DEFAULT |
| --- | --- | --- | --- | --- |
| BillingDb.BillCheckout | CheckoutId | uniqueidentifier | NOT NULL | Không |
| BillingDb.BillCheckout | BillId | uniqueidentifier | NULL | Không |
| BillingDb.BillCheckout | TableSessionRef | uniqueidentifier | NOT NULL | Không |
| BillingDb.BillCheckout | SourceHash | char(64) | NULL | Không |
| BillingDb.BillCheckout | Status | varchar(20) | NOT NULL | Không |
| BillingDb.BillCheckout | CreatedAt | datetime2(7) | NOT NULL | Không |
| BillingDb.BillCheckout | ReleasedAt | datetime2(7) | NULL | Không |
| OrderingDb.CheckoutLock | CheckoutId | uniqueidentifier | NOT NULL | Không |
| OrderingDb.CheckoutLock | BillIdRef | uniqueidentifier | NULL | Không |
| OrderingDb.CheckoutLock | TableSessionRef | uniqueidentifier | NOT NULL | Không |
| OrderingDb.CheckoutLock | SourceHash | char(64) | NULL | Không |
| OrderingDb.CheckoutLock | Status | varchar(20) | NOT NULL | Không |
| OrderingDb.CheckoutLock | CreatedAt | datetime2(7) | NOT NULL | Không |
| OrderingDb.CheckoutLock | ReleasedAt | datetime2(7) | NULL | Không |

Khóa/index và dây nối ERD:

- PK_BillCheckout(CheckoutId) và PK_CheckoutLock(CheckoutId).
- FK_BillCheckout_Bill: BillCheckout.BillId → Bill.BillId, nội bộ BillingDb, không cascade delete. Bill 1–n BillCheckout; mỗi checkout có thể chưa có bill (0..1).
- UX_BillCheckout_ActiveSession và UX_CheckoutLock_ActiveSession: UNIQUE trên TableSessionRef, WHERE ReleasedAt IS NULL. Mỗi phiên chỉ có một lượt chưa mở lại gọi món tại mỗi service.
- TableSession 1–n BillCheckout và TableSession 1–n CheckoutLock: quan hệ logic xuyên service qua TableSessionRef, không FK.
- Bill 1–n CheckoutLock: quan hệ logic qua BillIdRef (nullable), không FK xuyên database.
- CheckoutId đối chiếu cùng lượt giữa hai bảng là quan hệ logic tối đa 1–1; Ordering có thể chưa có bản ghi khi Billing còn Preparing.
- Không thêm CHECK hoặc DEFAULT. SourceHash/BillId có thể NULL khi chờ xử lý, không điền hash hoặc ID giả.

CreatedAt/ReleasedAt được backend ghi theo UTC. ReleasedAt chỉ thể hiện đã mở lại gọi món sau xác nhận của Ordering; không đồng nghĩa đã thanh toán hoặc đóng phiên. Thanh toán thành công không được vô tình giải phóng khóa gọi món.

Hai file SQL ở đây vẫn là script khởi tạo lại database, có DROP DATABASE ở đầu. Không chạy toàn bộ lên database đang có dữ liệu. Với database hiện có, dùng BillingCheckout.sql và OrderingCheckout.sql trong docker/sql/upgrades của repository backend; các script này có transaction, kiểm tra metadata và không xóa dữ liệu cũ.

Nguồn đồng bộ: phần DDL checkout trong docker/sql/schema/BillingDb.sql và docker/sql/schema/OrderingDb.sql của backend. Chỉ đồng bộ hai bảng checkout, không chép đè các bảng cũ hoặc đồng bộ Catalog/Restaurant/Identity.

Đã kiểm thử phần CREATE-only trên SQL Server thật bằng hai database tạm riêng: Billing có 23 bảng, Ordering có 13 bảng; mỗi bảng checkout có đúng 7 cột, timestamp datetime2(7), hash nullable, PK/index đúng và không có DEFAULT. BillCheckout có một FK nội bộ Bill; CheckoutLock không có FK. Hai database tạm đã được dọn sau khi kiểm tra; không chạy phần reset lên BillingDb/OrderingDb đang sử dụng.

## B2 — Nhận yêu cầu theo quầy và tiếp quản khi đổi ca

| Bảng | Thay đổi | Quan hệ |
| --- | --- | --- |
| BillCheckout | `CashRegisterId uniqueidentifier NULL`, không DEFAULT | FK nội bộ `FK_BillCheckout_CashRegister` đến CashRegister. Quầy 1–n lượt checkout, lượt cũ có thể chưa có quầy. |
| BillCheckout | `SubmittedAt datetime2(7) NULL`, không DEFAULT | Không đổi dây ERD. |
| CashRegister | UNIQUE index `UX_CashRegister_Restaurant` trên `RestaurantId` có sẵn | Quan hệ logic Restaurant 1–0..1 CashRegister. Không FK xuyên database. |

`BillingDb.sql` là script tạo lại và có DROP DATABASE. Với database đang dùng, chọn BillingDb rồi chạy `upgrades/BillingCheckoutSubmission.sql`. Script giữ bản ghi cũ, để hai cột mới NULL và dừng nếu một nhà hàng có nhiều quầy. Việc tiếp quản không chuyển Payment hoặc bút toán sang ca mới.

## B3 — Chốt hóa đơn và xác nhận đã đưa khách

| Bảng | Cột | Kiểu và mặc định | Quan hệ |
| --- | --- | --- | --- |
| BillCheckout | `PreparedByRef` | `uniqueidentifier NULL`, không DEFAULT | Tham chiếu logic đến Identity.User, 1–n. Không có FK xuyên database. |
| BillCheckout | `PreparedAt` | `datetime2(7) NULL`, không DEFAULT | Thời điểm Cashier chốt hóa đơn (UTC). |
| BillCheckout | `PresentedAt` | `datetime2(7) NULL`, không DEFAULT | Thời điểm Waiter phụ trách xác nhận đã đưa hóa đơn cho khách (UTC). |

Không thêm bảng, PK, FK, UNIQUE, CHECK hoặc index trong B3. Dữ liệu cũ giữ NULL. Với BillingDb đang dùng, áp dụng `BillingCheckoutSubmission.sql` trước, sau đó áp dụng `BillingCheckoutPreparation.sql`. Đã chạy thử trên SQL Server LocalDB cô lập và xác nhận chạy lặp giữ nguyên bản ghi cũ. Chưa áp dụng vào database đang dùng.

## B4 — Đồng bộ quyền sở hữu nhà hàng cho khoản thu hộ

`BillingDb.sql` đồng bộ cột `CashHandover.RestaurantId uniqueidentifier NULL`, không DEFAULT, và index nonclustered không UNIQUE `IX_CashHandover_RestaurantIsolation(RestaurantId)` với schema backend. Quan hệ Restaurant 1–n CashHandover là quan hệ logic. PK và FK nội bộ CashHandover → Payment giữ nguyên.

Với dữ liệu hiện có, chạy `upgrades/BillingCashHandoverRestaurantIsolation.sql` trên BillingDb. Script chỉ điền nhà hàng còn NULL khi hóa đơn và quầy nhận cùng thuộc một nhà hàng hợp lệ. Nếu dữ liệu không khớp, bản ghi giữ NULL để kiểm tra. Đã đối chiếu bảng tạo mới và thử nâng cấp hai lần trên SQL Server LocalDB cô lập. Chưa áp dụng vào database đang dùng.

## B5 — Đồng bộ dữ liệu link PayOS

`BillingDb.dbo.Payment` có thêm `ProviderPaymentLinkId varchar(100) NULL`, `ProviderCheckoutUrl varchar(2048) NULL` và `ProviderQrCode varchar(max) NULL` theo schema backend. Không DEFAULT hoặc thay đổi PK, FK, UNIQUE, CHECK, index và quan hệ ERD. `BankTransfer` là seed trong bảng `PaymentMethod` hiện có.

Với dữ liệu đang dùng, chạy `upgrades/BillingPayOs.sql` trên BillingDb. Script giữ NULL cho ba cột mới của bản ghi cũ và giữ nguyên `BankTransfer` nếu đã có, kể cả khi bị tắt. Đã kiểm tra tạo mới và nâng cấp lặp trên LocalDB cô lập. Repo này còn có khác biệt schema nền so với backend hiện tại, gồm cấu hình PayOS theo nhà hàng. Môi trường kiểm thử Gateway dùng schema backend.


## Unicode — 2026-11-24

Đã đổi 54 cột văn bản có sẵn từ varchar sang nvarchar, giữ độ dài và nullability. Chi tiết 56 cột của backend ở docs/database-change-log.md trong repository backend.

Baseline BillingDb.sql tại đây chưa có PaymentProviderConfig.ReturnUrl và CancelUrl và còn khác biệt nghiệp vụ với SQL Docker hiện hành. Không tự thêm các cột nghiệp vụ trong đợt Unicode. File upgrades/UnicodeText.sql yêu cầu đã áp dụng đầy đủ các upgrade nghiệp vụ từ backend hiện tại; script sẽ từ chối nếu schema thiếu, không tự gán hoặc xóa dữ liệu. Không dùng riêng file này để khẳng định toàn bộ baseline Billing đã đồng bộ.

Dữ liệu đã thành dấu ? không được tự khôi phục. Không xóa database hoặc volume khi nâng cấp.

## Đồng bộ toàn bộ schema với backend — 2026-11-28

Đồng bộ đầy đủ cả 7 file khởi tạo database (`IdentityDb.sql`, `RestaurantDb.sql`, `InventoryDb.sql`, `CatalogDb.sql`, `OrderingDb.sql`, `CustomerDb.sql`, `BillingDb.sql`) và toàn bộ 31 script trong `upgrades/` khớp 100% với `docker/sql/schema/` và `docker/sql/upgrades/` của repository `backend`.

Các nhóm thay đổi đã đồng bộ vào baseline khởi tạo mới:

- **Collation & SET options**: Chuẩn hóa `CREATE DATABASE ... COLLATE SQL_Latin1_General_CP1_CI_AS` và bật `SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;` cho cả 7 script để chạy ổn định cả trên SSMS lẫn `sqlcmd`.
- **Cô lập dữ liệu theo nhà hàng (Restaurant Isolation)**: Bổ sung cột `RestaurantId` / `RestaurantRef` cùng các index `IX_*_RestaurantIsolation` trên toàn bộ các bảng nghiệp vụ thuộc `BillingDb`, `CatalogDb`, `CustomerDb`, `InventoryDb`, `OrderingDb` và `IdentityDb.[User]`.
- **Cột `CreatedAt` mặc định `SYSUTCDATETIME()`**: Bổ sung trên 14 bảng danh mục/nghiệp vụ (`Bill`, `CashRegister`, `Category`, `Item`, `Option`, `OptionGroup`, `Customer`, `Ingredient`, `Unit`, `KitchenStation`, `KitchenAssignment`, `Restaurant`, `Area`, `Table`).
- **IdentityDb**: Bổ sung `User.RestaurantId`, `User.ProvisioningPending`, `IX_User_RestaurantId` và 5 bảng mới (`Notification`, `NotificationRecipient`, `Announcement`, `NotificationSetting`, `StaffTransfer`).
- **RestaurantDb**: Bổ sung 4 bảng mới (`NotificationOutbox`, `StaffTransferReceipt`, `TableTransferSession`, `RestaurantRegistration` cùng FK/CHECK/index).
- **InventoryDb**: Bổ sung 3 bảng mới (`Unit`, `IngredientUnit`, `StockIssue`), cột đơn vị quy đổi trên `GoodsReceiptItem`, cột `StockIssueId` cùng FK/index trên `StockMovement`.
- **OrderingDb**: Bổ sung 2 bảng mới (`NotificationOutbox`, `TableTransfer`), mở rộng cột đặt hàng online & hoàn tiền trên `[Order]`, cho phép `Cart.TableSessionRef` nullable cùng `CustomerUserRef`/`RestaurantRef`, và cập nhật `CancellationRequest` (`Reason nvarchar(1000)`, `Source`, `DecidedAt`, `DecisionReason`, `UX_CancellationRequest_PendingItem`).
- **BillingDb**: Bổ sung 2 bảng mới (`OnlinePayments`, `NotificationOutbox`), hoàn thiện `PaymentProviderConfig` (`RestaurantId NOT NULL`, `ReturnUrl`, `CancelUrl`, `Enabled`, `SecretReference varchar(max)`, `IX_PaymentProviderConfig_RestaurantId_Provider`), và seed đủ cả hai phương thức `Cash` và `BankTransfer` trong `PaymentMethod`.

> **Lưu ý**: 7 file `<Db>.sql` ở thư mục gốc là script khởi tạo mới (có `DROP DATABASE`). Với database đang có dữ liệu, chỉ chạy các script nâng cấp tương ứng trong thư mục `upgrades/` theo đúng thứ tự của `docker/sql/init.sh` bên backend.

## Đồng bộ toàn bộ schema và upgrades với backend — 2026-12-14

Đồng bộ đầy đủ cả 7 file khởi tạo database (`IdentityDb.sql`, `RestaurantDb.sql`, `InventoryDb.sql`, `CatalogDb.sql`, `OrderingDb.sql`, `CustomerDb.sql`, `BillingDb.sql`) và toàn bộ **47 script** trong `upgrades/` khớp 100% với `docker/sql/schema/`, `docker/sql/upgrades/` và `docker/sql/init.sh` của repository `backend` (`dev` @ `05bafd0`).

Tổng số bảng hiện hành sau khi chạy sạch từng script:
- `IdentityDb`: 9 bảng
- `RestaurantDb`: 16 bảng
- `InventoryDb`: 9 bảng
- `CatalogDb`: 9 bảng
- `OrderingDb`: 18 bảng
- `CustomerDb`: 8 bảng
- `BillingDb`: 32 bảng

Các cập nhật bổ sung so với đợt 2026-11-28:

- **IdentityDb**: Bổ sung unique index `UX_User_UserName` và `UX_User_Email` trên `dbo.[User]`.
- **RestaurantDb**: Bổ sung `Restaurant.LogoUrl`, `Restaurant.Latitude`, `Restaurant.Longitude`, cột `Reservation.RequestedAreaId` (nullable + FK `FK_Reservation_RequestedArea` + `IX_Reservation_RequestedAreaId`), và `Reservation.CustomerUserRef` + `IX_Reservation_CustomerUserRef_StartAt`.
- **InventoryDb**: Bổ sung `GoodsReceiptItem.PurchaseAmount`, `StockMovement.KitchenTaskRef`, `StockMovement.CookingCostSnapshot` và `IX_StockMovement_KitchenTaskRef_StockMovementId`.
- **CatalogDb**: Đồng bộ đầy đủ `Item`, `Category`, `OptionGroup`, `Option`, `Price`, `RecipeVersion`, `RecipeIngredient`, `RecipeMedia`, `ItemOptionGroup` (cùng script `upgrades/CatalogUnusedReturn.sql`).
- **OrderingDb**: Cập nhật khóa chính ghép `PK_KitchenAssignment (KitchenStationId, UserRef)`, bổ sung `KitchenTask.CookingCostSnapshot`, 6 cột giao hàng Lalamove trên `dbo.[Order]` (`FulfillmentType`, `DeliveryAddress`, `DeliveryLatitude`, `DeliveryLongitude`, `DeliveryNote`, `DeliveryFee`), và 3 bảng mới `OrderDelivery`, `DeliveryWebhook`, `OrderItemReturn`.
- **BillingDb**: Bổ sung 7 bảng mới (`PaymentCollection`, `PaymentCollectionBill`, `SponsoredItem`, `PaymentCollectionAttempt`, `LoyaltySettlementOutbox`, `JointBill`, `SessionItemCollectionDraft`), cột `Bill.PrimarySessionRef`, `BillCheckout.JointBillId` (kèm FK `FK_BillCheckout_JointBill` và `IX_BillCheckout_JointBillId`), và cột `OnlinePayments.ReportSnapshot`.
- **Upgrades (`upgrades/`)**: Đồng bộ đầy đủ toàn bộ 47 file SQL nâng cấp từ `backend/docker/sql/upgrades/`.

Đã chạy thử trực tiếp cả 7 file khởi tạo trên SQL Server LocalDB cô lập (không tác động database hiện có) và đối chiếu metadata catalog (`tables`, `columns`, kiểu dữ liệu, nullability, `DEFAULT`, `PK`, `FK`, `UNIQUE`, `CHECK`, `INDEX`): khớp 100% với luồng khởi tạo `docker/sql/init.sh` của `backend`.

## Dữ liệu mẫu đầy đủ (`seeddata.sql`) — 2026-12-14

Bổ sung file `seeddata.sql` (UTF-8 BOM, chạy trực tiếp được trên cả SSMS và `sqlcmd`) gộp đầy đủ toàn bộ dữ liệu demo nhà hàng **Sen Việt** (ngày dữ liệu `2026-12-14`) từ `backend/docker/sql/seed/*.sql` (`dev` @ `05bafd0`) theo đúng thứ tự nạp của `seed.sh`, kèm kiểm tra toàn vẹn chéo database từ `VerifyDemo.sql` ở cuối file.

- **Cách chạy**:
  1. Chạy đủ 7 file khởi tạo database (`IdentityDb.sql`, `RestaurantDb.sql`, `InventoryDb.sql`, `CatalogDb.sql`, `OrderingDb.sql`, `CustomerDb.sql`, `BillingDb.sql`).
  2. Chạy `seeddata.sql` một lần duy nhất (SSMS hoặc `sqlcmd -S <server> -b -r1 -i seeddata.sql`). Khi thành công sẽ in `Demo SQL invariants passed.`.
- **Quy mô dữ liệu đã kiểm thử thực tế trên SQL Server LocalDB cô lập**: tổng **8.314 dòng** trên 80/101 bảng (khớp 100% `demo-manifest.json`), gồm 8 vai trò, 20 tài khoản, 1 nhà hàng (`Sen Việt`), 3 khu vực, 10 bàn kèm QR, 12 lịch đặt bàn, 159 phiên bàn, 12 nguyên liệu với 1.286 bút toán kho FIFO, 5 danh mục, 14 món ăn & công thức, 3 trạm bếp với 7 phân công đầu bếp, 175 đơn hàng (521 món), 158 hóa đơn (474 dòng hóa đơn), 10 khách hàng tích điểm và 79 lượt đánh giá.
- **Tài khoản demo mặc định** (mật khẩu chung: `123`):
  - Quản trị / Quản lý: `admin` (`admin@sen-viet.test`), `manager` (`manager@sen-viet.test`), `platform-admin` (`platform-admin@sen-viet.test`)
  - Phục vụ / Thu ngân / Thủ kho: `waiter1`, `waiter2`, `cashier1`, `cashier2`, `inventory`
  - Bếp (nhiều đầu bếp theo trạm): `kitchen_hot`, `kitchen_hot2`, `kitchen_hot3`, `kitchen_bar`, `kitchen_bar2`, `kitchen_cold1`, `kitchen_cold2`
  - Khách hàng: `cust_1` (`an.nguyen@gmail.com`) đến `cust_5` (`em.hoang@gmail.com`)



