# 讀提交訊息,輸出 JSON 字串
undef $/; $_ = <STDIN>; s/\n+$//; $_ .= chr(10);
my $b = chr(92);
s/([$b$b"])/$b$1/g; s/\n/${b}n/g;
print '"', $_, '"';
