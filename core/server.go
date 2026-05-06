//go:build !cgo

package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"os"
	"runtime"
	"strconv"

	"github.com/metacubex/mihomo/log"
)

var conn io.ReadWriteCloser

func (result ActionResult) send() {
	data, err := result.Json()
	if err != nil {
		log.Errorln("ActionResult marshal error: method=%s id=%s err=%v", result.Method, result.Id, err)
		return
	}
	send(data)
}

func sendMessage(message Message) {
	result := ActionResult{
		Method: messageMethod,
		Data:   message,
	}
	result.send()
}

func send(data []byte) {
	if conn == nil {
		return
	}
	_, err := conn.Write(append(data, []byte("\n")...))
	if err != nil {
		log.Errorln("server write error: %v", err)
	}
}

func startServer(arg string) {
	var err error

	if runtime.GOOS == "windows" {
		conn, err = dialPipe(arg)
	} else {
		_, err = strconv.Atoi(arg)

		if err != nil {
			conn, err = net.Dial("unix", arg)
		} else {
			conn, err = net.Dial("tcp", fmt.Sprintf("127.0.0.1:%s", arg))
		}
	}
	if err != nil {
		panic(err.Error())
	}

	defer func(conn io.Closer) {
		_ = conn.Close()
	}(conn)

	reader := bufio.NewReader(conn)

	for {
		data, err := reader.ReadString('\n')
		if err != nil {
			if err != io.EOF {
				log.Errorln("server read error: %v", err)
			}
			return
		}
		var action = &Action{}

		err = json.Unmarshal([]byte(data), action)

		if err != nil {
			log.Errorln("server unmarshal error: %v (data: %q)", err, data)
			continue
		}

		result := ActionResult{
			Id:     action.Id,
			Method: action.Method,
		}

		go handleAction(action, result)
	}
}

func nextHandle(action *Action, result ActionResult) bool {
	return false
}
