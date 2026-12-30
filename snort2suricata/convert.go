package main

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"os"
	"regexp"
	"strings"
	"time"

	"github.com/google/gonids"
)

// maxLine is the longest line that can be read. The default, 64 KiB, is too
// short for some generated rules.
const maxLine = 16 * 1024 * 1024

// parseTime is far more than a rule needs.
const parseTime = 2 * time.Second

// ruleShape matches a rule, also one that is commented out.
var ruleShape = regexp.MustCompile(`^(#+\s*)?[a-z]+\s.*\(.*\)$`)

// parse calls gonids.ParseRule, which never returns for some lines that are
// not rules. Lines that don't look like a rule are not passed on, and the time
// limit is for those that do.
func parse(line string) (*gonids.Rule, error) {
	if !ruleShape.MatchString(line) {
		return nil, errors.New("not a rule")
	}
	type result struct {
		rule *gonids.Rule
		err  error
	}
	done := make(chan result, 1)
	go func() {
		rule, err := gonids.ParseRule(line)
		done <- result{rule, err}
	}()
	select {
	case r := <-done:
		return r.rule, r.err
	case <-time.After(parseTime):
		return nil, errors.New("the parser did not finish")
	}
}

// convert writes the rules in r to out as Suricata rules, and keeps comments.
// Rules that can't be converted are reported to errOut. It returns how many.
func convert(r io.Reader, out, errOut io.Writer) (failed int, err error) {
	scanner := bufio.NewScanner(r)
	scanner.Buffer(nil, maxLine)
	for n := 1; scanner.Scan(); n++ {
		line := strings.TrimSpace(scanner.Text())
		if line == "" {
			fmt.Fprintln(out)
			continue
		}
		rule, err := parse(line)
		if err != nil && strings.HasPrefix(line, "#") {
			fmt.Fprintln(out, line) // a comment
			continue
		}
		if err != nil {
			failed++
			fmt.Fprintf(errOut, "rule.txt:%d: not converted: %v\n", n, err)
			continue
		}
		fmt.Fprintln(out, rule)
	}
	return failed, scanner.Err()
}

func main() {
	f, err := os.Open("rule.txt")
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error opening file: %v\n", err)
		os.Exit(1)
	}
	failed, err := convert(f, os.Stdout, os.Stderr)
	f.Close()
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error reading file: %v\n", err)
	}
	if err != nil || failed > 0 {
		os.Exit(1)
	}
}
