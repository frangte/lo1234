package game

import (
	"encoding/json"
	"math/rand"
)

// ---------- Rock paper scissors (oẳn tù tì) ----------

type rpsRound struct {
	Choices [2]string `json:"choices"`
	Winner  int       `json:"winner"` // 0/1 or 2 draw
}

type rps struct {
	Round   int
	Score   [2]int
	Pending [2]string
	Last    *rpsRound
}

func newRPS() *rps { return &rps{Round: 1} }

func (g *rps) Kind() string { return RockPaper }

var rpsBeats = map[string]string{"rock": "scissors", "paper": "rock", "scissors": "paper"}

func (g *rps) Move(p int, data json.RawMessage) error {
	var m struct {
		Choice string `json:"choice"`
	}
	if err := json.Unmarshal(data, &m); err != nil {
		return ErrBadMove
	}
	if _, ok := rpsBeats[m.Choice]; !ok || g.Pending[p] != "" {
		return ErrBadMove
	}
	g.Pending[p] = m.Choice
	if g.Pending[0] == "" || g.Pending[1] == "" {
		return nil
	}
	r := &rpsRound{Choices: g.Pending, Winner: Draw}
	switch {
	case rpsBeats[g.Pending[0]] == g.Pending[1]:
		r.Winner = 0
	case rpsBeats[g.Pending[1]] == g.Pending[0]:
		r.Winner = 1
	}
	if r.Winner != Draw {
		g.Score[r.Winner]++
	}
	g.Last = r
	g.Pending = [2]string{}
	g.Round++
	return nil
}

func (g *rps) State(p int) any {
	return map[string]any{
		"round":     g.Round,
		"score":     g.Score,
		"you":       p,
		"myChoice":  g.Pending[p],
		"peerChose": g.Pending[1-p] != "",
		"last":      g.Last,
	}
}

// ---------- Would you rather (bạn chọn cái nào) ----------

type WYRQuestion struct {
	A string `json:"a"`
	B string `json:"b"`
}

var wyrQuestions = []WYRQuestion{
	{"Cả đời không được ăn trà sữa", "Cả đời không được ăn mì gói"},
	{"Đọc được suy nghĩ người khác", "Tàng hình được 10 phút mỗi ngày"},
	{"Đi Đà Lạt một mình", "Đi Vũng Tàu với cả lớp cũ"},
	{"Crush rep tin nhắn sau 3 ngày", "Crush seen không rep luôn"},
	{"Có 1 tỷ ngay bây giờ", "Có 100 triệu mỗi năm trong 15 năm"},
	{"Mất wifi 1 tuần", "Mất điện thoại 3 ngày"},
	{"Hát karaoke trước cả công ty", "Nhảy TikTok trước cả xóm"},
	{"Sống ở Sài Gòn mãi mãi", "Sống ở Hà Nội mãi mãi"},
	{"Luôn bị trễ 10 phút", "Luôn tới sớm 30 phút"},
	{"Nói thật 100% trong 1 ngày", "Không được nói gì trong 1 ngày"},
	{"Có người yêu chung lớp", "Có người yêu khác thành phố"},
	{"Ăn phở mỗi sáng", "Ăn bánh mì mỗi sáng"},
	{"Không bao giờ phải ngủ", "Không bao giờ phải ăn"},
	{"Được làm idol K-pop", "Được làm streamer triệu view"},
	{"Quay lại năm lớp 12", "Tua nhanh tới năm 40 tuổi"},
	{"Biết ngày mình chết", "Biết cách mình chết"},
	{"Lỡ like story của người yêu cũ", "Lỡ gửi tin nhắn chửi sếp vào nhóm công ty"},
	{"Đi làm 4 ngày/tuần lương thấp hơn", "Đi làm 6 ngày/tuần lương gấp đôi"},
	{"Nuôi một bé mèo", "Nuôi một bé chó"},
	{"Được ăn buffet miễn phí trọn đời", "Được đi máy bay miễn phí trọn đời"},
	{"Nhà ở biển", "Nhà ở núi"},
	{"Hết tiền giữa tháng", "Hết pin giữa đường"},
	{"Bị kẹt xe 2 tiếng", "Bị mưa ướt hết 30 phút"},
	{"Nói được mọi ngôn ngữ", "Chơi được mọi nhạc cụ"},
	{"Được đọc tin nhắn của crush", "Crush được đọc tin nhắn của mình"},
}

type wyrReveal struct {
	Q       WYRQuestion `json:"q"`
	Choices [2]string   `json:"choices"`
}

type wyr struct {
	order   []int
	idx     int
	Pending [2]string
	Last    *wyrReveal
	Same    int
}

func newWYR(rng *rand.Rand) *wyr {
	return &wyr{order: rng.Perm(len(wyrQuestions))}
}

func (g *wyr) Kind() string { return WouldRather }

func (g *wyr) current() WYRQuestion { return wyrQuestions[g.order[g.idx%len(g.order)]] }

func (g *wyr) Move(p int, data json.RawMessage) error {
	var m struct {
		Choice string `json:"choice"`
	}
	if err := json.Unmarshal(data, &m); err != nil || (m.Choice != "a" && m.Choice != "b") || g.Pending[p] != "" {
		return ErrBadMove
	}
	g.Pending[p] = m.Choice
	if g.Pending[0] == "" || g.Pending[1] == "" {
		return nil
	}
	if g.Pending[0] == g.Pending[1] {
		g.Same++
	}
	g.Last = &wyrReveal{Q: g.current(), Choices: g.Pending}
	g.Pending = [2]string{}
	g.idx++
	return nil
}

func (g *wyr) State(p int) any {
	return map[string]any{
		"q":         g.current(),
		"num":       g.idx + 1,
		"same":      g.Same,
		"you":       p,
		"myChoice":  g.Pending[p],
		"peerChose": g.Pending[1-p] != "",
		"last":      g.Last,
	}
}
