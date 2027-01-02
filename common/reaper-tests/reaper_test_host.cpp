// Runs REAPER for run-reaper-tests.sh on Windows, and does there what Bash can't:
// - REAPER runs on a Windows desktop of its own, which is never shown. No window appears on the screen, and the real
// mouse
//   doesn't reach them.
// - REAPER ends together with this program, and this program with its owner, also when that one is killed.
// - At most 5 REAPERs run at the same time on this PC. More slow each other down until tests run into their time limit.
// - It clicks in the windows of the extension for the tests, which ask for that through files. See HandleCommand().
//
// reaper_test_host --folder <folder> --timeout <seconds> --owner <process id> [--visible]
//     [--window <name> <title> <id of a control in it>]... -- <program> <arguments>...
//
// Ends with 0 when <folder>\result.txt exists.

#define NOMINMAX
#include <windows.h>

#include <commctrl.h>

#include <filesystem>
#include <fstream>
#include <sstream>
#include <stdio.h>
#include <string>
#include <vector>

#define REAPER_COUNT_MAX 5
#define TEXT_SIZE        512
#define MESSAGE_TEXT_ID  0xFFFF // of the text in a message box

// Other windows of REAPER can have a control with the same id, and a message box can have the same title.
struct WindowDescription
{
    std::wstring name; // that the tests use
    std::wstring title;
    int control;
};

struct Options
{
    std::filesystem::path folder;
    double timeout = 60.; // in seconds, without the wait for other runs
    DWORD ownerId = 0;
    bool isVisible = false;
    std::vector<WindowDescription> windows; // a message box of the extension has the title of the first one
    std::wstring commandLine;
};

static bool Fail(const char* what)
{
    fprintf(stderr, "error: %s (Windows error %lu)\n", what, GetLastError());
    return false;
}

static std::string ToUtf8(const wchar_t* text)
{
    int size = WideCharToMultiByte(CP_UTF8, 0, text, -1, nullptr, 0, nullptr, nullptr);
    std::string result(size, 0);
    WideCharToMultiByte(CP_UTF8, 0, text, -1, result.data(), size, nullptr, nullptr);
    result.pop_back(); // the 0 at the end
    return result;
}

static std::wstring FromUtf8(const std::string& text)
{
    int size = MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, nullptr, 0);
    std::wstring result(size, 0);
    MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, result.data(), size);
    result.pop_back(); // the 0 at the end
    return result;
}

// "a%20b" means "a b".
static std::string Unescape(const std::string& text)
{
    std::string result;
    for (size_t i = 0; i < text.size(); i++)
    {
        if (text[i] == '%' && i + 2 < text.size())
        {
            result += (char)strtol(text.substr(i + 1, 2).c_str(), nullptr, 16);
            i += 2;
        }
        else
        {
            result += text[i];
        }
    }
    return result;
}

static std::wstring GetTitle(HWND window)
{
    wchar_t text[TEXT_SIZE] = L"";
    GetWindowTextW(window, text, TEXT_SIZE);
    return text;
}

static std::wstring GetClass(HWND window)
{
    wchar_t text[64] = L"";
    GetClassNameW(window, text, 64);
    return text;
}

struct WindowSearch
{
    DWORD processId;
    std::vector<HWND> windows;
};

// Windows lists them all at once. Going from one to the next ends too early when another program closes a window.
static std::vector<HWND> FindMainWindows(DWORD processId)
{
    WindowSearch search = {processId, {}};
    EnumWindows(
        [](HWND window, LPARAM parameter) -> BOOL
        {
            WindowSearch* found = (WindowSearch*)parameter;
            DWORD owner = 0;
            GetWindowThreadProcessId(window, &owner);
            if (owner == found->processId)
            {
                found->windows.push_back(window);
            }
            return TRUE;
        },
        (LPARAM)&search
    );
    return search.windows;
}

static std::vector<HWND> FindChildWindows(HWND parent)
{
    std::vector<HWND> children;
    EnumChildWindows(
        parent,
        [](HWND window, LPARAM parameter) -> BOOL
        {
            ((std::vector<HWND>*)parameter)->push_back(window);
            return TRUE;
        },
        (LPARAM)&children
    );
    return children;
}

static bool IsDescribed(HWND window, const WindowDescription& description)
{
    return GetTitle(window) == description.title && GetDlgItem(window, description.control);
}

// Also finds a docked window. Returns null when it isn't open.
static HWND FindExtensionWindow(DWORD processId, const Options& options, const std::wstring& name)
{
    for (const WindowDescription& description : options.windows)
    {
        if (description.name != name)
        {
            continue;
        }
        for (HWND window : FindMainWindows(processId))
        {
            if (IsDescribed(window, description))
            {
                return window;
            }
            for (HWND child : FindChildWindows(window))
            {
                if (IsDescribed(child, description))
                {
                    return child;
                }
            }
        }
    }
    return nullptr;
}

// The message box of the extension, or null
static HWND FindMessageBox(DWORD processId, const Options& options)
{
    if (options.windows.empty())
    {
        return nullptr;
    }
    for (HWND window : FindMainWindows(processId))
    {
        if (GetClass(window) == L"#32770"
            && GetTitle(window) == options.windows[0].title
            && !IsDescribed(window, options.windows[0]))
        {
            return window;
        }
    }
    return nullptr;
}

// Gives a control a value, and tells its window that the user did it, as one step: when a timer of the window runs in
// between, it shows the old value again. Posted messages come before timers, and while the thread of the window is
// suspended, it can't take the first one before the second is there.
static void
PostChange(HWND control, UINT setMessage, WPARAM setWParam, LPARAM setLParam, HWND window, UINT message, WPARAM wParam)
{
    HANDLE thread = OpenThread(THREAD_SUSPEND_RESUME, FALSE, GetWindowThreadProcessId(window, nullptr));
    if (!thread || SuspendThread(thread) == (DWORD)-1)
    {
        Fail("The thread of the window can't be suspended.");
    }
    PostMessageW(control, setMessage, setWParam, setLParam);
    PostMessageW(window, message, wParam, (LPARAM)control);
    if (thread)
    {
        ResumeThread(thread);
        CloseHandle(thread);
    }
}

static void Click(HWND control, std::initializer_list<UINT> messages)
{
    for (UINT message : messages)
    {
        PostMessageW(control, message, MK_LBUTTON, 40);
    }
}

// Does to a control what the user would do. Posts what can open a message box, since sending it would wait for that.
static void UseControl(HWND window, HWND control, int id, const std::string& verb, const std::string& text)
{
    int value = (int)strtol(text.c_str(), nullptr, 10);
    if (verb == "click")
    {
        PostMessageW(control, BM_CLICK, 0, 0);
    }
    else if (verb == "slide")
    {
        PostChange(control, TBM_SETPOS, TRUE, value, window, WM_HSCROLL, SB_ENDSCROLL);
    }
    else if (verb == "choose")
    {
        PostChange(control, CB_SETCURSEL, value, 0, window, WM_COMMAND, MAKEWPARAM(id, CBN_SELCHANGE));
    }
    else if (verb == "drag") // to the right by this many pixels
    {
        PostMessageW(control, WM_LBUTTONDOWN, MK_LBUTTON, 40);
        PostMessageW(control, WM_MOUSEMOVE, MK_LBUTTON, 40 + value);
        PostMessageW(control, WM_LBUTTONUP, MK_LBUTTON, 40 + value);
    }
    else if (verb == "doubleclick")
    {
        Click(control, {WM_LBUTTONDOWN, WM_LBUTTONUP, WM_LBUTTONDBLCLK, WM_LBUTTONUP});
    }
    else if (verb == "wheel") // in steps. Sent, since REAPER redirects posted ones to the window under the mouse
                              // pointer.
    {
        SendMessageW(control, WM_MOUSEWHEEL, MAKEWPARAM(0, value * WHEEL_DELTA), 0);
    }
    else if (verb == "scroll")
    {
        SendMessageW(control, WM_HSCROLL, value, 0);
    }
    else if (verb == "press") // a key
    {
        PostMessageW(control, WM_KEYDOWN, value, 0);
    }
    else if (verb == "type") // over what the box has. The text is escaped as in a URL.
    {
        SendMessageW(control, EM_SETSEL, 0, -1);
        for (wchar_t character : FromUtf8(Unescape(text)))
        {
            PostMessageW(control, WM_CHAR, character, 0);
        }
    }

    // At a place in the control: x + y * 65536
    static const struct
    {
        const char* verb;
        UINT message;
    } MOUSE_MESSAGES[] = {
        {     "move",     WM_MOUSEMOVE},
        {     "down",   WM_LBUTTONDOWN},
        {       "up",     WM_LBUTTONUP},
        {"downagain", WM_LBUTTONDBLCLK},
        {"rightdown",   WM_RBUTTONDOWN},
        {  "rightup",     WM_RBUTTONUP},
    };

    for (const auto& mouse : MOUSE_MESSAGES)
    {
        if (verb == mouse.verb)
        {
            SendMessageW(control, mouse.message, 0, value);
        }
    }
}

// Does what a test asks for, as the user would, and returns the answer:
//     action <command>                      runs an action from REAPER's menu
//     box                                   "open" when a message box of the extension is open
//     message                               the text of that box
//     size <control> <any> <window>         width and height
//     <verb> <control> <value> <window>     see UseControl(); the text of the control afterwards
// "read" and other verbs without an effect only return the text.
static std::string HandleCommand(DWORD processId, const Options& options, const std::string& command)
{
    std::istringstream words(command);
    std::string verb;
    std::string id;
    std::string value; // can be empty
    std::string name;
    std::getline(words, verb, ' ');
    std::getline(words, id, ' ');
    std::getline(words, value, ' ');
    std::getline(words, name, ' ');
    int number = (int)strtol(id.c_str(), nullptr, 10);
    if (verb == "action")
    {
        for (HWND window : FindMainWindows(processId))
        {
            if (GetClass(window) == L"REAPERwnd")
            {
                PostMessageW(window, WM_COMMAND, number, 0);
            }
        }
        return "";
    }
    if (verb == "box")
    {
        return FindMessageBox(processId, options) ? "open" : "";
    }
    if (verb == "message")
    {
        return ToUtf8(GetTitle(GetDlgItem(FindMessageBox(processId, options), MESSAGE_TEXT_ID)).c_str());
    }

    HWND window = FindExtensionWindow(processId, options, FromUtf8(name));
    if (!window)
    {
        return "no window";
    }
    HWND control = GetDlgItem(window, number);
    if (verb == "size")
    {
        RECT client = {};
        GetClientRect(control, &client);
        return std::to_string(client.right) + " " + std::to_string(client.bottom);
    }
    UseControl(window, control, number, verb, value);
    wchar_t text[TEXT_SIZE] = L"";
    SendMessageW(control, WM_GETTEXT, TEXT_SIZE, (LPARAM)text);
    return ToUtf8(text);
}

// Reads a file and deletes it, as one step. Returns false when there is none, or when the test that renames it into
// place still holds it. Then the next turn gets it.
static bool TakeFile(const std::filesystem::path& path, std::string* text)
{
    HANDLE file = CreateFileW(
        path.c_str(),
        GENERIC_READ | DELETE,
        FILE_SHARE_READ,
        nullptr,
        OPEN_EXISTING,
        FILE_FLAG_DELETE_ON_CLOSE,
        nullptr
    );
    if (file == INVALID_HANDLE_VALUE)
    {
        return false;
    }
    char buffer[4096] = "";
    DWORD size = 0;
    bool isRead = ReadFile(file, buffer, sizeof(buffer), &size, nullptr);
    CloseHandle(file);
    text->assign(buffer, size);
    return isRead;
}

// A test writes command.txt and waits for command.txt.reply. In answer.txt is the button of the next message box: "OK"
// or another.
static void HandleFiles(DWORD processId, const Options& options)
{
    std::string text;
    HWND box = FindMessageBox(processId, options);
    if (box && TakeFile(options.folder / "answer.txt", &text))
    {
        PostMessageW(box, WM_COMMAND, text.rfind("OK", 0) == 0 ? IDOK : IDCANCEL, 0);
    }

    if (TakeFile(options.folder / "command.txt", &text))
    {
        std::string reply = HandleCommand(processId, options, text);
        std::filesystem::path unfinished = options.folder / "reply.tmp";
        std::ofstream(unfinished, std::ios::binary) << reply << "\n";
        std::error_code ignored;
        std::filesystem::rename(unfinished, options.folder / "command.txt.reply", ignored);
    }
}

// Waits until fewer than REAPER_COUNT_MAX others run. Windows frees the place of a run that was killed.
static bool WaitForTurn(HANDLE owner)
{
    HANDLE handles[REAPER_COUNT_MAX + 1] = {};
    for (int i = 0; i < REAPER_COUNT_MAX; i++)
    {
        handles[i] = CreateMutexW(nullptr, FALSE, (L"reaper-tests-" + std::to_wstring(i)).c_str());
    }
    handles[REAPER_COUNT_MAX] = owner;
    DWORD result = WaitForMultipleObjects(REAPER_COUNT_MAX + 1, handles, FALSE, INFINITE);
    if (result == WAIT_FAILED)
    {
        return Fail("The wait for other runs failed.");
    }
    return result != WAIT_OBJECT_0 + REAPER_COUNT_MAX; // The handles stay open until this program ends.
}

static HANDLE StartReaper(const Options& options, DWORD* processId)
{
    HANDLE job = CreateJobObjectW(nullptr, nullptr); // Its handle stays open until this program ends.
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = {};
    limits.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    if (!SetInformationJobObject(job, JobObjectExtendedLimitInformation, &limits, sizeof(limits)))
    {
        Fail("The job for REAPER can't be made.");
        return nullptr;
    }

    std::wstring desktopName = L"reaper-tests-" + std::to_wstring(GetCurrentProcessId());
    STARTUPINFOW startup = {sizeof(startup)};
    startup.dwFlags = STARTF_USESHOWWINDOW;
    startup.wShowWindow = SW_SHOWMINNOACTIVE;
    if (!options.isVisible)
    {
        HDESK desktop = CreateDesktopW(desktopName.c_str(), nullptr, nullptr, 0, GENERIC_ALL, nullptr);
        if (!desktop || !SetThreadDesktop(desktop)) // which makes its windows visible to this program
        {
            Fail("The desktop for REAPER can't be made.");
            return nullptr;
        }
        startup.lpDesktop = desktopName.data();
    }

    PROCESS_INFORMATION process = {};
    std::wstring commandLine = options.commandLine;
    if (!CreateProcessW(
            nullptr,
            commandLine.data(),
            nullptr,
            nullptr,
            FALSE,
            CREATE_SUSPENDED,
            nullptr,
            options.folder.c_str(),
            &startup,
            &process
        ))
    {
        Fail("REAPER can't be started.");
        return nullptr;
    }
    bool isInJob = AssignProcessToJobObject(job, process.hProcess);
    if (!isInJob)
    {
        Fail("REAPER can't be put into the job.");
        TerminateProcess(process.hProcess, 1);
    }
    ResumeThread(process.hThread);
    CloseHandle(process.hThread);
    *processId = process.dwProcessId;
    return isInJob ? process.hProcess : nullptr;
}

static bool WaitForResult(HANDLE reaper, DWORD processId, HANDLE owner, const Options& options)
{
    // A change in the folder ends the wait, so that a test gets its reply when REAPER runs it the next time.
    HANDLE change = FindFirstChangeNotificationW(options.folder.c_str(), FALSE, FILE_NOTIFY_CHANGE_FILE_NAME);
    HANDLE handles[] = {reaper, owner, change};
    ULONGLONG start = GetTickCount64();
    std::error_code ignored;
    while (!std::filesystem::exists(options.folder / "result.txt", ignored))
    {
        DWORD result = WaitForMultipleObjects(3, handles, FALSE, 20);
        if (result == WAIT_OBJECT_0)
        {
            DWORD exitCode = 0;
            GetExitCodeProcess(reaper, &exitCode);
            fprintf(stderr, "error: REAPER ended by itself, with exit code 0x%08lX\n", exitCode);
            return false;
        }
        if (result == WAIT_OBJECT_0 + 1)
        {
            fprintf(stderr, "error: The program that started this run has ended.\n");
            return false;
        }
        if (result == WAIT_OBJECT_0 + 2)
        {
            FindNextChangeNotification(change);
        }
        if ((double)(GetTickCount64() - start) > options.timeout * 1000.)
        {
            fprintf(
                stderr,
                "error: REAPER wrote no result in %.0f s (a hang, a crash or an unexpected dialog)\n",
                options.timeout
            );
            return false;
        }
        HandleFiles(processId, options);
    }
    Sleep(100); // REAPER may still write it.
    return true;
}

static bool ReadOptions(int count, wchar_t** arguments, Options* options)
{
    int i = 1;
    while (i < count && wcscmp(arguments[i], L"--") != 0)
    {
        std::wstring option = arguments[i];
        int valueCount = option == L"--visible" ? 0 : option == L"--window" ? 3 : 1;
        if (i + valueCount >= count)
        {
            return false;
        }
        wchar_t** values = arguments + i + 1;
        if (option == L"--folder")
        {
            options->folder = values[0];
        }
        else if (option == L"--timeout")
        {
            options->timeout = _wtof(values[0]);
        }
        else if (option == L"--owner")
        {
            options->ownerId = (DWORD)_wtoi(values[0]);
        }
        else if (option == L"--visible")
        {
            options->isVisible = true;
        }
        else if (option == L"--window")
        {
            options->windows.push_back({values[0], values[1], _wtoi(values[2])});
        }
        else
        {
            return false;
        }
        i += 1 + valueCount;
    }
    for (i++; i < count; i++)
    {
        options->commandLine += std::wstring(options->commandLine.empty() ? L"" : L" ") + L"\"" + arguments[i] + L"\"";
    }
    return !options->folder.empty() && options->ownerId && !options->commandLine.empty();
}

int wmain(int count, wchar_t** arguments)
{
    Options options;
    if (!ReadOptions(count, arguments, &options))
    {
        fprintf(stderr, "error: The options are wrong. See reaper_test_host.cpp.\n");
        return 2;
    }
    HANDLE owner = OpenProcess(SYNCHRONIZE, FALSE, options.ownerId);
    if (!owner)
    {
        fprintf(stderr, "error: The program that started this run has ended.\n");
        return 2;
    }
    if (!WaitForTurn(owner))
    {
        return 2;
    }
    DWORD processId = 0;
    HANDLE reaper = StartReaper(options, &processId);
    if (!reaper)
    {
        return 2;
    }
    bool hasResult = WaitForResult(reaper, processId, owner, options);
    // Not only by the end of the job, since the folder can be deleted only after that.
    TerminateProcess(reaper, 0);
    WaitForSingleObject(reaper, 10000);
    return hasResult ? 0 : 1;
}
