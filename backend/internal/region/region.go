// Package region knows Vietnam's 34 provinces (after the 2025 merger) and maps
// IP-geolocation region names (old 63-province names, English or Vietnamese,
// e.g. Cloudflare's cf-region header) onto them.
package region

import "strings"

type Province struct {
	Code string
	Name string
}

// All 34 provincial units, north to south. Codes are shared with the web client.
var All = []Province{
	{"tuyenquang", "Tuyên Quang"}, {"caobang", "Cao Bằng"}, {"laichau", "Lai Châu"}, {"laocai", "Lào Cai"},
	{"thainguyen", "Thái Nguyên"}, {"dienbien", "Điện Biên"}, {"langson", "Lạng Sơn"}, {"sonla", "Sơn La"},
	{"phutho", "Phú Thọ"}, {"bacninh", "Bắc Ninh"}, {"quangninh", "Quảng Ninh"}, {"hanoi", "Hà Nội"},
	{"haiphong", "Hải Phòng"}, {"hungyen", "Hưng Yên"}, {"ninhbinh", "Ninh Bình"}, {"thanhhoa", "Thanh Hóa"},
	{"nghean", "Nghệ An"}, {"hatinh", "Hà Tĩnh"}, {"quangtri", "Quảng Trị"}, {"hue", "Huế"},
	{"danang", "Đà Nẵng"}, {"quangngai", "Quảng Ngãi"}, {"gialai", "Gia Lai"}, {"daklak", "Đắk Lắk"},
	{"khanhhoa", "Khánh Hòa"}, {"lamdong", "Lâm Đồng"}, {"dongnai", "Đồng Nai"}, {"tayninh", "Tây Ninh"},
	{"hcm", "TP.HCM"}, {"dongthap", "Đồng Tháp"}, {"vinhlong", "Vĩnh Long"}, {"angiang", "An Giang"},
	{"cantho", "Cần Thơ"}, {"camau", "Cà Mau"},
}

var byCode = map[string]Province{}

// old (pre-2025) and alternative names -> new code. Keys are normalized with key().
var aliases = map[string]string{}

func init() {
	for _, p := range All {
		byCode[p.Code] = p
		aliases[key(p.Name)] = p.Code
		aliases[p.Code] = p.Code
	}
	merged := map[string][]string{
		"tuyenquang": {"Hà Giang"},
		"laocai":     {"Yên Bái"},
		"thainguyen": {"Bắc Kạn", "Bac Can"},
		"phutho":     {"Vĩnh Phúc", "Hòa Bình", "Hoa Binh"},
		"bacninh":    {"Bắc Giang"},
		"hungyen":    {"Thái Bình"},
		"haiphong":   {"Hải Dương"},
		"ninhbinh":   {"Hà Nam", "Nam Định"},
		"quangtri":   {"Quảng Bình"},
		"hue":        {"Thừa Thiên Huế", "Thua Thien-Hue"},
		"danang":     {"Quảng Nam"},
		"quangngai":  {"Kon Tum"},
		"gialai":     {"Bình Định"},
		"daklak":     {"Phú Yên", "Dak Lak", "Đắc Lắc"},
		"khanhhoa":   {"Ninh Thuận"},
		"lamdong":    {"Đắk Nông", "Dak Nong", "Bình Thuận"},
		"dongnai":    {"Bình Phước"},
		"tayninh":    {"Long An"},
		"hcm":        {"Hồ Chí Minh", "Ho Chi Minh", "Saigon", "Sài Gòn", "Bình Dương", "Bà Rịa - Vũng Tàu", "Ba Ria-Vung Tau"},
		"dongthap":   {"Tiền Giang"},
		"vinhlong":   {"Bến Tre", "Trà Vinh"},
		"angiang":    {"Kiên Giang"},
		"cantho":     {"Sóc Trăng", "Hậu Giang"},
		"camau":      {"Bạc Liêu"},
		"hanoi":      {"Ha Noi"},
		"thanhhoa":   {"Thanh Hoa"},
	}
	for code, names := range merged {
		for _, n := range names {
			aliases[key(n)] = code
		}
	}
}

// Valid reports whether code is one of the 34 province codes.
func Valid(code string) bool { _, ok := byCode[code]; return ok }

// Name returns the display name for a code ("" if unknown).
func Name(code string) string { return byCode[code].Name }

// Guess maps a geolocation region name (e.g. "Ho Chi Minh", "Phu Yen Province",
// "Thành phố Đà Nẵng") to a province code, or "" when it cannot tell.
func Guess(region string) string {
	return aliases[key(region)]
}

var viet = strings.NewReplacer(
	"à", "a", "á", "a", "ả", "a", "ã", "a", "ạ", "a", "ă", "a", "ằ", "a", "ắ", "a", "ẳ", "a", "ẵ", "a", "ặ", "a",
	"â", "a", "ầ", "a", "ấ", "a", "ẩ", "a", "ẫ", "a", "ậ", "a", "è", "e", "é", "e", "ẻ", "e", "ẽ", "e", "ẹ", "e",
	"ê", "e", "ề", "e", "ế", "e", "ể", "e", "ễ", "e", "ệ", "e", "ì", "i", "í", "i", "ỉ", "i", "ĩ", "i", "ị", "i",
	"ò", "o", "ó", "o", "ỏ", "o", "õ", "o", "ọ", "o", "ô", "o", "ồ", "o", "ố", "o", "ổ", "o", "ỗ", "o", "ộ", "o",
	"ơ", "o", "ờ", "o", "ớ", "o", "ở", "o", "ỡ", "o", "ợ", "o", "ù", "u", "ú", "u", "ủ", "u", "ũ", "u", "ụ", "u",
	"ư", "u", "ừ", "u", "ứ", "u", "ử", "u", "ữ", "u", "ự", "u", "ỳ", "y", "ý", "y", "ỷ", "y", "ỹ", "y", "ỵ", "y", "đ", "d",
)

// key normalizes a place name: lowercase, no diacritics, no "province"/"city"
// words, letters only.
func key(s string) string {
	s = viet.Replace(strings.ToLower(strings.TrimSpace(s)))
	for _, w := range []string{"province", "city"} {
		s = strings.ReplaceAll(s, w, " ")
	}
	s = strings.TrimSpace(s)
	for _, p := range []string{"thanh pho ", "tinh ", "tp. ", "tp."} {
		s = strings.TrimPrefix(s, p)
	}
	var b strings.Builder
	for _, r := range s {
		if r >= 'a' && r <= 'z' {
			b.WriteRune(r)
		}
	}
	return b.String()
}
