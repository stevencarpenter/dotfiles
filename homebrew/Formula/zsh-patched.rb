# zsh 5.9.3 plus upstream change 52468. See docs/packages.md for when to remove it.
class ZshPatched < Formula
  desc "UNIX shell (command interpreter), with the read -s echo repair"
  homepage "https://www.zsh.org/"
  url "https://downloads.sourceforge.net/project/zsh/zsh/5.9.3/zsh-5.9.3.tar.xz"
  mirror "https://www.zsh.org/pub/zsh-5.9.3.tar.xz"
  sha256 "460a07591097aab196da8befad6941e9495bd8412d1470e2fc3fac6b74d40c26"
  license all_of: [
    "MIT-Modern-Variant",
    "GPL-2.0-only",
    "GPL-2.0-or-later",
    "ISC",
  ]

  depends_on "texinfo" => :build
  depends_on "ncurses"
  depends_on "pcre2"

  # Upstream commit 3406089647393c7593e37ee0661a179a9d848c49, ported to 5.9.3.
  patch :DATA

  deny_network_access!

  def install
    # Not pkgshare: that is share/zsh-patched for this formula name.
    args = %W[
      --enable-fndir=#{share}/zsh/functions
      --enable-scriptdir=#{share}/zsh/scripts
      --enable-site-fndir=#{HOMEBREW_PREFIX}/share/zsh/site-functions
      --enable-site-scriptdir=#{HOMEBREW_PREFIX}/share/zsh/site-scripts
      --enable-runhelpdir=#{share}/zsh/help
      --enable-maildir-support
      --enable-multibyte
      --enable-pcre
      --enable-zsh-secure-free
      --enable-unicode9
      --enable-etcdir=/etc
      --with-tcsetpgrp
    ]

    system "./configure", *args, *std_configure_args, "DL_EXT=bundle"

    inreplace ["Makefile", "Src/Makefile"],
              "$(libdir)/$(tzsh)/$(VERSION)", "$(libdir)"

    system "make", "install"
    system "make", "install.info"
  end

  test do
    require "pty"

    output = +""
    PTY.spawn(bin/"zsh", "-f", "-c", "read -rs x; print n=$#x") do |r, w, pid|
      sleep 1
      w.write "hunter2\r"
      begin
        r.each_line { |line| output << line }
      rescue Errno::EIO
        nil
      end
      Process.wait(pid)
    end
    assert_match "n=7", output
    refute_match "hunter2", output
    system bin/"zsh", "-c", "zmodload zsh/pcre"
  end
end

__END__
--- a/Src/builtin.c
+++ b/Src/builtin.c
@@ -6387,9 +6387,9 @@
     } else
 	readfd = izle = 0;
 
-    if (OPT_ISSET(ops,'s') && SHTTY == readfd) {
+    if (OPT_ISSET(ops,'s') && isatty(readfd)) {
 	struct ttyinfo ti;
-	gettyinfo(&ti);
+	fdgettyinfo(readfd, &ti);
 	saveti = ti;
 	resettty = 1;
 #ifdef HAS_TIO
@@ -6397,7 +6397,7 @@
 #else
 	ti.sgttyb.sg_flags &= ~ECHO;
 #endif
-	settyinfo(&ti);
+	fdsettyinfo(readfd, &ti);
     }
 
     /* handle prompt */
@@ -6435,9 +6435,9 @@
         delim = (unsigned char) ((delimstr[0] == Meta) ?
 			delimstr[1] ^ 32 : delimstr[0]);
 #endif
-	if (SHTTY == readfd) {
+	if (isatty(readfd)) {
 	    struct ttyinfo ti;
-	    gettyinfo(&ti);
+	    fdgettyinfo(readfd, &ti);
 	    if (! resettty) {
 	      saveti = ti;
 	      resettty = 1;
@@ -6449,7 +6449,7 @@
 #else
 	    ti.sgttyb.sg_flags |= CBREAK;
 #endif
-	    settyinfo(&ti);
+	    fdsettyinfo(readfd, &ti);
 	}
     }
     if (OPT_ISSET(ops,'t')) {
@@ -6484,8 +6484,8 @@
 			   timeout)) {
 		if (keys && !zleactive && !isem)
 		    settyinfo(&shttyinfo);
-		else if (resettty && SHTTY != -1)
-		    settyinfo(&saveti);
+		else if (resettty)
+		    fdsettyinfo(readfd, &saveti);
 		if (haso) {
 		    fclose(shout);
 		    shout = oshout;
@@ -6596,7 +6596,7 @@
 	    if (isem)
 		while (val > 0 && read(SHTTY, &d, 1) == 1 && d != '\n');
 	    else if (resettty) {
-		settyinfo(&shttyinfo);
+		fdsettyinfo(readfd, &saveti);
 		resettty = 0;
 	    }
 	    if (haso) {
@@ -6625,8 +6625,8 @@
 	    setsparam(reply, metafy(buf, bptr - buf, META_REALLOC));
 	else
 	    zfree(buf, bptr - buf + 1);
-	if (resettty && SHTTY != -1)
-	    settyinfo(&saveti);
+	if (resettty)
+	    fdsettyinfo(readfd, &saveti);
 	return eof;
     }
 
@@ -6836,8 +6836,8 @@
 	    *pp++ = NULL;
 	    setaparam(reply, p);
 	}
-	if (resettty && SHTTY != -1)
-	    settyinfo(&saveti);
+	if (resettty)
+	    fdsettyinfo(readfd, &saveti);
 	return c == EOF;
     }
     buf = bptr = (char *)zalloc(bsiz = 64);
@@ -6965,8 +6965,8 @@
 	    break;
     }
     *bptr = '\0';
-    if (resettty && SHTTY != -1)
-	settyinfo(&saveti);
+    if (resettty)
+	fdsettyinfo(readfd, &saveti);
     /* final assignment of reply, etc. */
     if (OPT_ISSET(ops,'e') || OPT_ISSET(ops,'E')) {
 	zputs(buf, stdout);
--- a/Src/utils.c
+++ b/Src/utils.c
@@ -1744,6 +1744,13 @@
 /**/
 mod_export void
 gettyinfo(struct ttyinfo *ti)
+{
+    fdgettyinfo(SHTTY, ti);
+}
+
+/**/
+mod_export void
+fdgettyinfo(int SHTTY, struct ttyinfo *ti)
 {
     if (SHTTY != -1) {
 #ifdef HAVE_TERMIOS_H
@@ -1770,6 +1777,13 @@
 mod_export void
 settyinfo(struct ttyinfo *ti)
 {
+    fdsettyinfo(SHTTY, ti);
+}
+
+/**/
+mod_export void
+fdsettyinfo(int SHTTY, struct ttyinfo *ti)
+{
     if (SHTTY != -1) {
 #ifdef HAVE_TERMIOS_H
 # ifdef HAVE_TCGETATTR